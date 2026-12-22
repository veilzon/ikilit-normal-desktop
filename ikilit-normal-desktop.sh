#!/usr/bin/env bash
# i-Kilit'i kaldırmadan devre dışı bırakıp LightDM'yi normal masaüstüne çevirir.
# İnteraktiftir: her adımı gösterir ve onay ister.
# Kullanım: sudo bash ikilit-normal-desktop.sh [varsayilan_oturum]
# Örnek:    sudo bash ikilit-normal-desktop.sh cinnamon
# Not: LightDM'ye dokunmaz; yeniden başlatma gerekir.
# Geri almak için: yedek .bak dosyalarını eski adlarına döndürün ve
#   sudo rm -f /etc/lightdm/lightdm.conf.d/99-normal-session.conf
#   sudo systemctl enable ikilit.service && sudo reboot
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
	echo "Bu betik root olarak çalıştırılmalı: sudo bash $0 [varsayilan_oturum]" >&2
	exit 1
fi

# curl | bash ile çalıştırılsa bile soruları terminalden okuyabilmek için /dev/tty kullan.
if { exec 3<>/dev/tty; } 2>/dev/null; then
	TTY=/dev/tty
else
	echo "Hata: etkileşimli terminal (/dev/tty) bulunamadı." >&2
	echo "Betiği indirip terminalde çalıştırın: sudo bash ikilit-normal-desktop.sh" >&2
	exit 1
fi

CONF_DIR=/etc/lightdm/lightdm.conf.d
NORMAL_CONF="$CONF_DIR/99-normal-session.conf"
STAMP="$(date +%Y%m%d-%H%M%S)"

backup() {
	local f="$1"
	[ -e "$f" ] || [ -L "$f" ] || return 0
	local b="${f}.bak"
	if [ -e "$b" ] || [ -L "$b" ]; then
		b="${f}.bak.${STAMP}"
	fi
	mv -- "$f" "$b"
	echo "Yedeklendi: $f -> $b"
}

exists() {
	[ -e "$1" ] || [ -L "$1" ]
}

ask_yes() {
	local prompt="$1" def="${2:-e}" reply
	while true; do
		printf '%s ' "$prompt"
		read -r reply < "$TTY" || reply=""
		reply="${reply:-$def}"
		case "${reply,,}" in
			e|evet|y|yes) return 0 ;;
			h|hayır|hayir|n|no) return 1 ;;
			*) printf 'Lütfen "e" veya "h" yazın.\n' ;;
		esac
	done
}

# Oturumun gerçekten kurulu ve açılabilir olduğunu komutlarla doğrula
# (ikilit-session betiğinin kontrol mantığıyla aynı).
session_ready() {
	local name="${1,,}"
	case "$name" in
		xfce*)
			command -v xfce4-session >/dev/null 2>&1 && command -v xfce4-panel >/dev/null 2>&1
			;;
		cinnamon*)
			{ command -v cinnamon-session >/dev/null 2>&1 || command -v cinnamon-session-cinnamon >/dev/null 2>&1; } &&
				command -v cinnamon >/dev/null 2>&1
			;;
		mate*)
			command -v mate-session >/dev/null 2>&1 && command -v mate-panel >/dev/null 2>&1
			;;
		lxqt*)
			{ command -v startlxqt >/dev/null 2>&1 || command -v lxqt-session >/dev/null 2>&1; } &&
				command -v lxqt-panel >/dev/null 2>&1
			;;
		*)
			return 1
			;;
	esac
}

# --- Ortamı incele (henüz hiçbir şeyi değiştirme) ---
shopt -s nullglob
avail=()
ready=()
for f in /usr/share/xsessions/*.desktop; do
	n="$(basename "$f" .desktop)"
	nl="${n,,}"
	# ikilit ve eski i-kilit / ikilit-* oturumlarını dışla
	case "$nl" in
		*kilit*) continue ;;
	esac
	avail+=("$n")
	if session_ready "$n"; then
		ready+=(1)
	else
		ready+=(0)
	fi
done
shopt -u nullglob

if [ "${#avail[@]}" -eq 0 ]; then
	echo "Hata: /usr/share/xsessions altında ikilit dışında oturum bulunamadı." >&2
	exit 1
fi

# Varsayılan / önerilen oturumu belirle
DEFAULT_SESSION="${1:-}"
DEFAULT_IDX=""
if [ -n "$DEFAULT_SESSION" ]; then
	for i in "${!avail[@]}"; do
		if [ "${avail[$i]}" = "$DEFAULT_SESSION" ]; then
			DEFAULT_IDX="$i"
			break
		fi
	done
	if [ -z "$DEFAULT_IDX" ]; then
		echo "Hata: '$DEFAULT_SESSION' adlı bir oturum yok. Mevcut: ${avail[*]}" >&2
		exit 1
	fi
else
	for pref in xfce cinnamon mate lxqt; do
		for i in "${!avail[@]}"; do
			case "${avail[$i],,}" in
				"$pref"*) ;;
				*) continue ;;
			esac
			if [ "${ready[$i]}" = "1" ]; then
				DEFAULT_IDX="$i"
				break 2
			fi
		done
	done
	if [ -z "$DEFAULT_IDX" ]; then
		echo "Hata: kurulu ve hazır bir normal oturum bulunamadı." >&2
		echo "Mevcut oturumlar: ${avail[*]}" >&2
		echo "Elle seçmek için: sudo bash $0 <oturum_adi>" >&2
		exit 1
	fi
fi

# Diğer LightDM dosyalarında kalan autologin-user satırlarını not et
other_autologin="$(grep -rlsE '^[[:space:]]*autologin-user=' /etc/lightdm --include='*.conf' 2>/dev/null | grep -v '/55-ikilit-autologin\.conf$' || true)"

echo "=============================================="
echo "  i-Kilit -> Normal Masaüstü (interaktif)"
echo "=============================================="
echo "Hiçbir değişiklik onaylamadan uygulanmaz."
echo

# --- Adım 1: Servisler ---
echo "=== Adım 1/4: ikilit servislerini açılıştan kaldırma ==="
echo "  - ikilit.service        (şu an: $(systemctl is-enabled ikilit.service 2>/dev/null || echo bilinmiyor))"
echo "  - ikilit-update.service (şu an: $(systemctl is-enabled ikilit-update.service 2>/dev/null || echo bilinmiyor))"
echo "  LightDM servisine dokunulmayacak."
if ! ask_yes "Bu adım onaylansın mı? [E/h]:" e; then
	echo "İptal edildi; hiçbir değişiklik yapılmadı."
	exit 0
fi
echo

# --- Adım 2: LightDM ikilit ayarları ---
echo "=== Adım 2/4: ikilit LightDM ayarlarını yedekleme ==="
to_backup=()
for f in "$CONF_DIR/50-ikilit.conf" "$CONF_DIR/55-ikilit-autologin.conf"; do
	if exists "$f"; then
		to_backup+=("$f")
		echo "  Yedeklenecek/kaldırılacak: $f -> $(basename "$f").bak"
	fi
done
if [ "${#to_backup[@]}" -eq 0 ]; then
	echo "  Yedeklenecek ikilit LightDM ayarı bulunamadı (zaten kaldırılmış olabilir)."
else
	if ! ask_yes "Bu dosyalar yedeklenip devre dışı bırakılsın mı? [E/h]:" e; then
		echo "İptal edildi; hiçbir değişiklik yapılmadı."
		exit 0
	fi
fi
echo

# --- Adım 3: Normal oturum seçimi ---
echo "=== Adım 3/4: Normal masaüstü oturumu seçimi ==="
for i in "${!avail[@]}"; do
	marker=""
	[ "${ready[$i]}" = "1" ] && marker=" [hazır]" || marker=" [hazır değil]"
	if [ "$i" = "$DEFAULT_IDX" ]; then
		printf '  %d) %-14s%s  (varsayılan)\n' "$((i + 1))" "${avail[$i]}" "$marker"
	else
		printf '  %d) %-14s%s\n' "$((i + 1))" "${avail[$i]}" "$marker"
	fi
done
while true; do
	printf 'Normal oturum numarası [%d]: ' "$((DEFAULT_IDX + 1))"
	read -r sel < "$TTY" || sel=""
	sel="${sel:-$((DEFAULT_IDX + 1))}"
	if [[ "$sel" =~ ^[0-9]+$ ]]; then
		sel=$((10#$sel))
		if [ "$sel" -ge 1 ] && [ "$sel" -le "${#avail[@]}" ]; then
			SESSION="${avail[$((sel - 1))]}"
			break
		fi
	fi
	printf 'Geçersiz seçim. 1-%d arasında bir numara yazın.\n' "${#avail[@]}"
done
if ! session_ready "$SESSION"; then
	echo "Uyarı: $SESSION için beklenen masaüstü komutlarından bazıları yok."
	echo "Yine de bu oturum yazılacak; açılmazsa betiği başka oturumla çalıştırabilirsin."
fi
echo

# --- Adım 4: Yazılacak ayarı onayla ---
echo "=== Adım 4/4: LightDM normal oturum ayarı ==="
echo "Yazılacak dosya: $NORMAL_CONF"
echo "İçeriği:"
echo "  [Seat:*]"
echo "  user-session=$SESSION"
echo "  autologin-session=$SESSION"
echo "(autologin-user eklenmiyor; açılışta giriş ekranı gelir.)"
if [ -n "$other_autologin" ]; then
	echo
	echo "Dikkat: şu LightDM dosyalarında başka autologin-user satırları var; bunlara dokunulmayacak:"
	echo "$other_autologin" | sed 's/^/  - /'
fi
if ! ask_yes "Bu ayar yazılsın mı? [E/h]:" e; then
	echo "İptal edildi; hiçbir değişiklik yapılmadı."
	exit 0
fi
echo

# --- Özet ve son onay ---
echo "=== Özet ==="
echo "  1) systemctl disable ikilit.service ikilit-update.service"
if [ "${#to_backup[@]}" -eq 0 ]; then
	echo "  2) LightDM ikilit ayarı: (dosya yok, işlem yok)"
else
	echo "  2) Yedekle/kaldır: ${to_backup[*]}"
fi
echo "  3) $NORMAL_CONF -> user-session=$SESSION"
if ! ask_yes "Değişiklikler uygulansın mı? [E/h]:" e; then
	echo "İptal edildi; hiçbir değişiklik yapılmadı."
	exit 0
fi
echo

# --- Uygula ---
systemctl disable ikilit.service 2>/dev/null || true
systemctl disable ikilit-update.service 2>/dev/null || true

install -d -m 0755 "$CONF_DIR"
for f in "${to_backup[@]}"; do
	backup "$f"
done

cat > "$NORMAL_CONF" <<EOF
[Seat:*]
user-session=${SESSION}
autologin-session=${SESSION}
EOF
chmod 0644 "$NORMAL_CONF"
echo "Yazıldı: $NORMAL_CONF (user-session=${SESSION})"

systemctl daemon-reload || true

echo
echo "=== Durum ==="
printf 'ikilit.service:        %s\n' "$(systemctl is-enabled ikilit.service 2>/dev/null || true)"
printf 'ikilit-update.service: %s\n' "$(systemctl is-enabled ikilit-update.service 2>/dev/null || true)"
printf 'lightdm.service:       %s\n' "$(systemctl is-enabled lightdm.service 2>/dev/null || true)"
echo
echo "Kalan autologin-user satırları (olmamalı):"
grep -rnE '^[[:space:]]*autologin-user=' /etc/lightdm --include='*.conf' 2>/dev/null || echo "  (yok)"
echo
echo "Aktif LightDM oturum ayarları:"
grep -rnE '^[[:space:]]*(user-session|autologin-session|autologin-user)=' "$CONF_DIR" --include='*.conf' 2>/dev/null || true
echo

if ask_yes "Şimdi yeniden başlatılsın mı? [e/H]:" h; then
	echo "Yeniden başlatılıyor..."
	systemctl reboot
else
	echo "Hazır. Daha sonra elle yeniden başlat: sudo reboot"
	echo "Mevcut oturumda watchdog çalışmaya devam eder; reboot ile temizlenir."
fi

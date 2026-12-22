#!/usr/bin/env bash
# i-Kilit'i kaldırmadan devre dışı bırakıp LightDM'yi normal masaüstüne çevirir.
# Kullanım: sudo bash ikilit-normal-desktop.sh [oturum_adi]
# Örnek:    sudo bash ikilit-normal-desktop.sh xfce
# Not: LightDM'ye dokunmaz; yeniden başlatma gerekir.
# Geri almak için: yedek .bak dosyalarını eski adlarına döndürün ve
#   sudo rm -f /etc/lightdm/lightdm.conf.d/99-normal-session.conf
#   sudo systemctl enable ikilit.service && sudo reboot
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
	echo "Bu betik root olarak çalıştırılmalı: sudo bash $0 [oturum_adi]" >&2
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

# 1) ikilit servislerini açılıştan kaldır (LightDM'ye dokunma)
systemctl disable ikilit.service 2>/dev/null || true
systemctl disable ikilit-update.service 2>/dev/null || true

# 2) Normal oturumu seç
shopt -s nullglob
avail=()
for f in /usr/share/xsessions/*.desktop; do
	n="$(basename "$f" .desktop)"
	# ikilit ve eski i-kilit / ikilit-* oturumlarını dışla
	case "$n" in
		*[Kk]ilit*) continue ;;
	esac
	avail+=("$n")
done
shopt -u nullglob

if [ "${#avail[@]}" -eq 0 ]; then
	echo "Hata: /usr/share/xsessions altında ikilit dışında oturum bulunamadı." >&2
	exit 1
fi

SESSION="${1:-}"
if [ -z "$SESSION" ]; then
	for pref in xfce cinnamon mate lxqt; do
		for n in "${avail[@]}"; do
			case "$n" in
				"$pref"*)
					if session_ready "$n"; then
						SESSION="$n"
						break 2
					fi
					;;
			esac
		done
	done
	if [ -z "$SESSION" ]; then
		echo "Hata: kurulu ve hazır bir normal oturum bulunamadı." >&2
		echo "Mevcut oturumlar: ${avail[*]}" >&2
		echo "Elle seçmek için: sudo bash $0 <oturum_adi>" >&2
		exit 1
	fi
	echo "Normal oturum otomatik seçildi: $SESSION (mevcut: ${avail[*]})"
else
	if [ ! -f "/usr/share/xsessions/${SESSION}.desktop" ]; then
		echo "Hata: /usr/share/xsessions/${SESSION}.desktop yok. Mevcut: ${avail[*]}" >&2
		exit 1
	fi
	if ! session_ready "$SESSION"; then
		echo "Uyarı: $SESSION için beklenen masaüstü komutlarından bazıları bulunamadı; yine de seçiliyor." >&2
	fi
fi

install -d -m 0755 "$CONF_DIR"

# 3) ikilit LightDM ayarlarını yedekle/kaldır
backup "$CONF_DIR/50-ikilit.conf"
backup "$CONF_DIR/55-ikilit-autologin.conf"

# 4) Normal oturumu açıkça varsayılan yap (autologin yok)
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
echo "Hazır. Şimdi yeniden başlatın: sudo reboot"
echo "Mevcut oturumda watchdog çalışmaya devam eder; reboot ile temizlenir."

if [ "${REBOOT:-0}" = "1" ]; then
	echo "REBOOT=1 verildi; yeniden başlatılıyor..."
	systemctl reboot
fi

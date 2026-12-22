# i-Kilit Normal Masaüstüne Dönüş

Pardus / Pardus ETAP tahtalarda i-Kilit'i kaldırmadan devre dışı bırakıp LightDM'yi normal masaüstü oturumuna (XFCE / Cinnamon / MATE / LXQt) döndüren küçük bir betik.

## Ne yapar?

- `ikilit.service` ve `ikilit-update.service` servislerini açılıştan kaldırır (`systemctl disable`).
- `/etc/lightdm/lightdm.conf.d/50-ikilit.conf` ve `55-ikilit-autologin.conf` dosyalarını `.bak` uzantısıyla yedekler.
- Mevcut normal oturumları (`xfce`, `cinnamon`, `mate`, `lxqt`) listeler; adayın gerçekten kurulu ve açılabilir olduğunu `xfce4-session`/`xfce4-panel`, `cinnamon-session`/`cinnamon` gibi komutlarla doğrular. Kullanıcıya numarayla seçim sorar ve seçilen oturumu `/etc/lightdm/lightdm.conf.d/99-normal-session.conf` dosyasına `user-session` + `autologin-session` olarak yazar. `ikilit` / `i-kilit` içeren oturum adları dışlanır.
- **İnteraktiftir:** 4 adımı tek tek gösterir, her adım için onay ister; son özet onayı verilmeden hiçbir değişiklik uygulanmaz.
- **LightDM'yi kapatmaz.**
- Otomatik giriş bırakmaz; açılışta LightDM giriş ekranı gelir.
- Değişikliklerin geçerli olması için yeniden başlatma gerekir (betik sonunda sorar).

## Hızlı kurulum (curl)

Betik soruları `/dev/tty` üzerinden okur; bu yüzden `curl | sudo bash` ile de etkileşimli çalışır, ama mutlaka bir terminalde çalıştırın:

```sh
curl -fsSL https://raw.githubusercontent.com/veilzon/ikilit-normal-desktop/main/ikilit-normal-desktop.sh | sudo bash
```

Varsayılan oturum seçimini önceden belirlemek için (örneğin Cinnamon):

```sh
curl -fsSL https://raw.githubusercontent.com/veilzon/ikilit-normal-desktop/main/ikilit-normal-desktop.sh | sudo bash -s -- cinnamon
```

İndirip çalıştırmak istersen:

```sh
curl -fsSL -o ikilit-normal-desktop.sh https://raw.githubusercontent.com/veilzon/ikilit-normal-desktop/main/ikilit-normal-desktop.sh
sudo bash ikilit-normal-desktop.sh
```

Kurulumdan sonra yeniden başlat:

```sh
sudo reboot
```

## Geri alma

```sh
sudo rm -f /etc/lightdm/lightdm.conf.d/99-normal-session.conf
# Yedekleri geri taşı:
sudo mv /etc/lightdm/lightdm.conf.d/50-ikilit.conf.bak /etc/lightdm/lightdm.conf.d/50-ikilit.conf
sudo mv /etc/lightdm/lightdm.conf.d/55-ikilit-autologin.conf.bak /etc/lightdm/lightdm.conf.d/55-ikilit-autologin.conf
sudo systemctl enable ikilit.service
sudo reboot
```

Yedek adları çakışırsa zaman damgalı olabilir (`*.bak.YYYYMMDD-HHMMSS`); geri alırken `ls /etc/lightdm/lightdm.conf.d/` ile kontrol edin.

## Notlar

- `ikilit-update.service` disable edildiği ve watchdog artık açılışta başlamadığı için (yeniden başlatma sonrası) i-Kilit'in kendi otomatik güncelleme mekanizması çalışmaz.
- Ancak paket dışarıdan yeniden kurulur veya yükseltilirse (ör. yeni bir `.deb`'in elle `dpkg -i` ile kurulması ya da paket yöneticisi/başka bir güncelleyici tarafından `ikilit` paketinin güncellenmesi) `postinst` betiği `ikilit.service` ve `ikilit-update.service` servislerini tekrar `enable` eder; dpkg da `50-ikilit.conf` conffile'ını geri getirebilir. Böyle bir kurulum/yükseltme sonrası betiği tekrar çalıştırmak gerekebilir.
- Betik çalıştırıldıktan sonra yeniden başlatmadan önce hâlâ çalışan watchdog (disable `--now` kullanılmadığı için) oturum süresince etkin kalabilir; bu yüzden değişikliğin tam oturması için yeniden başlatın.
- Bu betik yalnızca yapılandırma değiştirir; `ikilit` paketini kaldırmaz, kullanıcı hesaplarına dokunmaz.
- `light-locker.desktop` yönlendirmesi (divert) paket kaldırılana kadar yerinde kalır; masaüstünü kullanmaya engel değildir.

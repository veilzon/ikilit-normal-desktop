# i-Kilit Normal Masaüstüne Dönüş

Pardus / Pardus ETAP tahtalarda i-Kilit'i kaldırmadan devre dışı bırakıp LightDM'yi normal masaüstü oturumuna (XFCE / Cinnamon / MATE / LXQt) döndüren küçük bir betik.

## Ne yapar?

- `ikilit.service` ve `ikilit-update.service` servislerini açılıştan kaldırır (`systemctl disable`).
- `/etc/lightdm/lightdm.conf.d/50-ikilit.conf` ve `55-ikilit-autologin.conf` dosyalarını `.bak` uzantısıyla yedekler.
- Mevcut normal oturumu (`xfce`, `cinnamon`, `mate`, `lxqt`) otomatik bulur; adayın gerçekten kurulu ve açılabilir olduğunu `xfce4-session`/`xfce4-panel`, `cinnamon-session`/`cinnamon` gibi komutlarla doğrular ve `/etc/lightdm/lightdm.conf.d/99-normal-session.conf` dosyasına `user-session` + `autologin-session` olarak yazar. `ikilit` / `i-kilit` içeren oturum adları dışlanır.
- **LightDM'yi kapatmaz.**
- Otomatik giriş bırakmaz; açılışta LightDM giriş ekranı gelir.
- Değişikliklerin geçerli olması için yeniden başlatma gerekir.

## Hızlı kurulum (curl)

```sh
curl -fsSL https://raw.githubusercontent.com/veilzon/ikilit-normal-desktop/main/ikilit-normal-desktop.sh | sudo bash
```

Belirli bir oturumu açıkça seçmek için (örneğin Cinnamon):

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

- Paket güncellemesi gelirse `ikilit` paketinin `postinst` betiği servisi tekrar `enable` edebilir ve `50-ikilit.conf` dosyasını geri getirebilir. Güncelleme sonrası gerekirse betiği tekrar çalıştırın.
- Bu betik yalnızca yapılandırma değiştirir; `ikilit` paketini kaldırmaz, kullanıcı hesaplarına dokunmaz.
- `light-locker.desktop` yönlendirmesi (divert) paket kaldırılana kadar yerinde kalır; masaüstünü kullanmaya engel değildir.

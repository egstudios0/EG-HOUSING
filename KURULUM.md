# Kurulum

Gerekenler: **ox_lib**, **oxmysql**, OneSync, bir altyapı (Qbox, QBCore ya da ESX) ve bir envanter (listesi README içinde).

## 1. Klasörü koy
`eg-housing` klasörünü `resources` içine at. **Adını değiştirme.**

## 2. server.cfg dosyasına ekle
Altyapının, envanterin ve target scriptinin altına:

```cfg
ensure ox_lib
ensure oxmysql
# ... altyapın, envanterin, target ...
ensure eg-housing
```

## 3. Eski ev scriptini kapat
İki ev scripti birbirine karışır. Hangisi varsa `server.cfg` içinden satırını sil:
`qbx_properties`, `qb-houses`, `qb-apartments`, `esx_property`, `ps-housing`, `qs-housing`.

## 4. config.lua dosyasını aç
Dili seç. Gerisi `'auto'`, kendisi bulur.

## 5. Sunucuyu aç
Tablolar ve meslek kendisi kurulur. Konsolda şöyle bir satır çıkar:

```
framework esx | inventory ox_inventory | target ox_target | garage builtin | music xsound | language tr
```

Eksik bir şey varsa altındaki satır ne yapacağını söyler.

## Sonra oyunda bir kez
1. `/setjob 1 realestate 2`: seni kıdemli emlakçı yapar.
2. `/realestate`: bir evin önünde dur ve ilk evini kur.

## İsteğe bağlı resimler
Bunlar şart değil. Çekmezsen her şey çalışır, pencerelerde jaluziler kapalı durur.
- `/homeviews`: oyundan şehir manzarası çeker ve pencerelerin arkasında gösterir. Yaklaşık üç dakika.
- `/homephotos`: bahçe eşyalarının ve kendi eklediğin eşyaların mağaza resmini çeker.

Bitince scripti yeniden başlat.

## Eşyalar
Soygun `lockpick` ister, mutfakta `coffee`, `sandwich`, `burger` ve `grapejuice` yapılır.
Çoğu sunucuda vardır. Yoksa `install/items/` içinden kopyala.

## Linkle müzik
Scriptin dört parçası ve doğrudan linkler her zaman çalar. YouTube ve SoundCloud için bir ses scripti gerekir.
**xsound** bedava: https://github.com/Xogy/xsound. `ensure xsound` satırını `ensure eg-housing` üstüne koy, başka ayar yok.
Kendi radyon için sitesini `config.lua` içindeki `music.sites` listesine ekle.

## Garaj
Qbox `qbx_garages` kullanır. Diğer sunucularda kendi garajımız hemen çalışır: park yerine gir, E ile bırak.
Kapıdan garaja yürü, arabanın yanında F ile bin ve çık.

## Bir şey çalışmıyorsa

| Görünen | Çözüm |
| --- | --- |
| `No framework found` | `ensure eg-housing` satırını altyapının altına al |
| `... does not run` | O script `ensure eg-housing` üstünde yok |
| Yazılar `door.enter` gibi | `config.lua` içindeki dilin `locales/` içinde dosyası yok |
| Ev boş ve beyaz | `stream/` eksik kopyalanmış, klasörü yeniden kopyala |
| Depo açılmıyor | Envanterin listede yok, `bridge/inventory_server.lua` dosyasına bak |
| YouTube linki sessiz | Ses scripti çalışmıyor ya da videonun sahibi izin vermiyor |
| `The folder must be called eg-housing` | Klasörün adını geri değiştir |

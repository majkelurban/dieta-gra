# Apka mobilna (następca spejs-app)

Źródło: wątek posiłki (rozmowa 9.11.2026). Stan: koncept, nic nie budujemy teraz.

## Po co
- Obecna apka (Python + jeden index.html, /root/spejs-app) działa, ale to łaty na łatach, bez testów.
- Majkel chce ją zrobić "poprawnie" w Railsach (jego konik), po postawieniu Linuksa obok Windowsa.
- Funkcje do przeniesienia: plan 14 dni, zakupy ze spiżarnią, Gotuj, Dziś (kroki, wyjścia, suplementy), trening, postępy, gra (XP, streak, bossy), ceny z paragonów, oceny posiłków.

## Ustalenia
- Start: Rails + PWA (dodanie do ekranu początkowego), zero kosztów, bez sklepów.
- Hotwire Native dopiero gdy zabraknie push / aparatu (paragony) / widżetu.
- React Native odradzony (dwa języki, dwa projekty). To z ogólnej wiedzy, niesprawdzone.
- iOS: własna apka poza App Store = konto Developer 99 USD/rok albo podpis wygasający co 7 dni.
- Wielu użytkowników możliwych: od pierwszego dnia User + user_id w tabelach osobistych; cele (kcal, białko, kroki) jako ustawienia usera.
- Dane zdrowotne wrażliwe (RODO) przy obcych osobach.
- Przepisy dietetyczki to jej treści z PDF: przed udostępnianiem innym zapytać ją o prawa.
- Migracja: eksport bazy spejs.db do CSV/SQL z user_id = 1; reguły produktów (produkty_rules.py) i heurystyka IO do przeniesienia.

## Do ustalenia
- Kiedy start (Linux obok Windowsa), hosting (Tailscale vs VPS), czy ktoś poza Majkelem ma używać.

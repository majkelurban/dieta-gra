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

## Dwa pomysły (głosówka Majkla, 9.11.2026)

### A. Marketplace przepisów dla twórców (fit-influencerzy)
- Twórcy sprzedają dziś e-booki/PDF-y z jadłospisami, niewygodne w użyciu; własnej apki nie mają.
- Panel sterowania dla twórcy: dodawanie przepisów, jadłospisów.
- Użytkownik korzysta z apki i ma jadłospisy danego twórcy.
- Premium: komponowanie własnych dni z przepisów różnych twórców, autoplaner (lubi / nie lubi, oceny posiłków -> układanie dni).

### B. Apka do grywalizacji, odchudzania i celów
- Tak jak obecna spejs-app (XP, streak, bossy, kroki, wyjścia, plan, zakupy).
- Otwarty problem: skąd brać przepisy? Użytkownicy sami wgrywają PDF-y/własne? Inny sposób?

### Uwagi Spejsa (do dyskusji, niesprawdzone)
- A i B się łączą: B jest klientem, A jest źródłem treści. A rozwiązuje problem przepisów z B.
- Ryzyka A: prawa autorskie, umowy z twórcami, płatności/podział przychodu, zimny start (bez twórców brak użytkowników).
- Ryzyko B z wgrywaniem PDF-ów: parsowanie niespójnych PDF-ów (pokazała to praca przy przepisach dietetyczki), prawa autorskie przy udostępnianiu.

## Cel (9.11.2026)
- Na razie dla siebie, ale z zamiarem zarabiania (własny produkt). Architektura od razu pod wielu userów i twórców (User, user_id, autor przepisu, role).

## Zakres produktu vs moduły prywatne (9.11.2026)
- Wyjścia z domu (drabinka, odczucia) to funkcja specyficzna dla Majkla, w produkcie dla innych jej nie ma. Suplementy/leki ZOSTAJĄ jako funkcja produktu (odznaczanie i pilnowanie przyjmowania; korekta Majkla). Fokus: jedzenie, plan, zakupy, trening, suplementy, postępy, grywalizacja.
- Architektura: moduły włączane per user (feature flags), żeby Majkel miał swoje, a reszta nie. Dane z tych modułów nie wchodzą do gita ani do produktu.

## Suplementy w produkcie (9.11.2026)
- Funkcja nazywa się "suplementy": użytkownik sam wpisuje nazwy i odznacza przyjęcie. Apka niczego nie podpowiada, nie ocenia, nie radzi dawek ani interakcji.
- Jeśli ktoś wpisze tam lek, to jego decyzja. W regulaminie: apka to checklista, nie porada medyczna.

## Decyzje schematu (9.11.2026, v2)
- ID: uuid (UUIDv7). user_settings -> user_goals. Makra produktu w osobnych polach.
- Warianty przepisu pod cel kcal (1600/1800/2000/2400): każdy wariant ma własne gramy (variant_ingredients); auto = przeliczony, manual = ręcznie dopracowany przez twórcę; scale_mode linear|fixed.
- Kroki przepisu jako rekordy (recipe_steps), z czasem i flagą aktywny.
- Listy zakupów jako byty (shopping_lists/items/item_sources, product_packages), pozycje ręczne.
- Grywalizacja w tabelach (levels, quest/boss definitions, challenges twórców), plan_features dla premium.

import html
G=[
("Konta i moduły","#6aa9ff",[
 ("users","konto; role: user / creator / admin",[("id","bigint PK",""),("email","citext UNIQUE",""),("display_name","text",""),("role","text","user|creator|admin"),("timezone","text","Europe/Warsaw"),("created_at","timestamptz","")]),
 ("user_settings","cele per user (dziś stałe w kodzie)",[("user_id","bigint PK FK→users",""),("kcal_cel","int","2000"),("bialko_cel_g","int","130"),("kroki_cel","int","7000"),("waga_cel_kg","numeric(5,1)","")]),
 ("user_modules","feature flags: wyjścia tylko u Majkla",[("user_id","bigint FK→users",""),("module","text","wyjscia|suplementy|trening|gra"),("enabled","bool","")]),
]),
("Katalog (wspólny + twórcy)","#7ee08f",[
 ("product_categories","mięso, nabiał, warzywa…",[("id","bigint PK",""),("nazwa","text","")]),
 ("products","produkt, wartości na 100 g",[("id","bigint PK",""),("owner_user_id","bigint FK→users NULL","NULL = globalny, inaczej prywatny"),("category_id","bigint FK",""),("nazwa","text",""),("kcal100 / b100 / t100 / w100","numeric",""),("blonnik100","numeric",""),("gestosc","numeric","g/ml"),("g_szt","numeric","gramy na sztukę"),("zrodlo / usda_opis","text",""),("jakosc","text","usda|szacunek")]),
 ("recipes","przepis; autor = user (twórca lub sam użytkownik)",[("id","bigint PK",""),("author_id","bigint FK→users","kto dodał"),("nazwa","text",""),("typ","text","śniadanie|obiad|kolacja|przekąska"),("kcal / bialko / tluszcz / weglowodany / blonnik","numeric","na porcję"),("porcje","text",""),("instrukcja","text","kroki"),("tekst_zrodlowy","text","oryginał (PDF)"),("zrodlo","text",""),("jakosc","text","dietetyczka|szacunek"),("uwagi","text",""),("visibility","text","private|collection|public"),("czas_min","int","")]),
 ("recipe_ingredients","skład przepisu",[("id","bigint PK",""),("recipe_id","bigint FK",""),("product_id","bigint FK",""),("g","numeric","całość"),("g_porcja","numeric",""),("szt","int",""),("tekst","text","oryginalna linia")]),
 ("recipe_tags","tagi przepisu",[("recipe_id","bigint FK",""),("tag","text","PK razem")]),
 ("collections","jadłospis / pakiet twórcy (zamiast e-booka)",[("id","bigint PK",""),("creator_id","bigint FK→users",""),("nazwa","text",""),("opis","text",""),("cena_gr","int NULL","później: płatności"),("published","bool","")]),
 ("collection_recipes","przepisy w pakiecie",[("collection_id","bigint FK",""),("recipe_id","bigint FK",""),("kolej","int","")]),
]),
("Jedzenie użytkownika","#ffc46a",[
 ("meal_plan","plan na dni (dziś: plan)",[("id","bigint PK",""),("user_id","bigint FK",""),("data","date",""),("pora","text",""),("recipe_id","bigint FK",""),("porcja","numeric","x0.5–x2")]),
 ("food_log","co zjedzone (dziś: dziennik)",[("id","bigint PK",""),("user_id","bigint FK",""),("data","date",""),("pora","text",""),("recipe_id","bigint FK NULL",""),("nazwa","text",""),("porcja","numeric",""),("kcal / bialko / tluszcz / weglowodany","numeric","")]),
 ("recipe_ratings","oceny 1–10 dla autoplanera",[("user_id","bigint FK",""),("recipe_id","bigint FK","PK razem"),("ocena","int",""),("notka","text",""),("data","date","")]),
 ("pantry_items","spiżarnia",[("id","bigint PK",""),("user_id","bigint FK",""),("product_id","bigint FK NULL",""),("nazwa","text",""),("ilosc_g","numeric","zamiast tekstu"),("miejsce","text","lodówka|szafki|zamrażarka|przyprawy"),("termin","date",""),("notka","text","")]),
 ("shopping_checks","odhaczenia listy zakupów",[("user_id","bigint FK",""),("data_od / data_do","date",""),("product_id","bigint FK",""),("done / auto","bool","")]),
 ("prices","ceny z paragonów",[("id","bigint PK",""),("user_id","bigint FK",""),("product_id","bigint FK NULL",""),("nazwa_paragon","text",""),("cena","numeric",""),("ilosc / jednostka","numeric / text",""),("data","date",""),("sklep","text",""),("promo","bool","")]),
]),
("Trening","#d58bff",[
 ("exercises","ćwiczenia",[("id","bigint PK",""),("owner_user_id","bigint FK NULL","NULL = globalne"),("nazwa","text",""),("serie","int",""),("zakres_powt","text",""),("jednostka","text","kg|min")]),
 ("workout_templates","szablony (FBW A/B…)",[("id","bigint PK",""),("user_id","bigint FK",""),("typ","text",""),("exercise_id","bigint FK",""),("kolej","int","")]),
 ("workouts","trening w danym dniu",[("id","bigint PK",""),("user_id","bigint FK",""),("data","date",""),("typ","text",""),("uwagi","text","")]),
 ("workout_sets","serie",[("id","bigint PK",""),("workout_id","bigint FK",""),("exercise_id","bigint FK",""),("nr","int",""),("ciezar","numeric",""),("powt","numeric","")]),
]),
("Postępy i grywalizacja","#ff8b8b",[
 ("body_measurements","waga i talia",[("user_id","bigint FK",""),("data","date","PK razem"),("kg","numeric(5,1)",""),("talia_cm","numeric(5,1)","raz w tygodniu")]),
 ("steps_log","kroki",[("user_id","bigint FK",""),("data","date","PK razem"),("kroki","int","")]),
 ("game_events","opcjonalnie: XP, bossy, nagrody",[("id","bigint PK",""),("user_id","bigint FK",""),("data","date",""),("typ","text","quest|boss|streak"),("xp","int",""),("meta","jsonb","")]),
]),
("Suplementy (checklista, bez porad)","#6fe0d0",[
 ("supplements","użytkownik sam wpisuje nazwę",[("id","bigint PK",""),("user_id","bigint FK",""),("nazwa","text","dowolny tekst"),("dawka","text","wolny tekst"),("pora","text","rano|obiad|wieczór")]),
 ("supplement_log","odznaczenia",[("user_id","bigint FK",""),("supplement_id","bigint FK",""),("data","date","PK razem")]),
]),
("Moduł prywatny Majkla (flaga 'wyjscia')","#aaaaaa",[
 ("outings","wyjścia z domu",[("id","bigint PK",""),("user_id","bigint FK",""),("data","date",""),("godz","time",""),("typ","text","osiedle|dalej|sklep|siłownia|inne"),("odczucie","text","spoko|lekko|ciężko|bardzo"),("gdzie / notka","text","")]),
 ("outing_ladder","drabinka wyzwań",[("id","bigint PK",""),("user_id","bigint FK",""),("nazwa","text",""),("opis","text",""),("done_at","date NULL","")]),
]),
("Później (monetyzacja)","#888",[
 ("subscriptions","premium",[("id","bigint PK",""),("user_id","bigint FK",""),("plan","text",""),("status","text",""),("okres_do","timestamptz","")]),
 ("purchases","zakup pakietu twórcy",[("id","bigint PK",""),("user_id","bigint FK",""),("collection_id","bigint FK",""),("kwota_gr","int",""),("data","timestamptz","")]),
]),
]
e=html.escape
out=['<!doctype html><html lang="pl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Schemat bazy – apka</title><style>body{background:#12141a;color:#e6e8ee;font:14px system-ui,sans-serif;margin:0;padding:16px}h1{font-size:20px}h2{font-size:16px;margin:28px 0 10px;padding-left:10px;border-left:4px solid var(--c)}.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(330px,1fr));gap:12px}.t{background:#1b1e27;border:1px solid #2a2e3a;border-radius:8px;overflow:hidden}.t h3{margin:0;padding:8px 10px;font-size:14px;background:#232733;color:var(--c)}.t p{margin:0;padding:4px 10px 6px;color:#9aa0b4;font-size:12px}table{width:100%;border-collapse:collapse}td{padding:3px 10px;border-top:1px solid #262a36;vertical-align:top;font-size:12px}td:nth-child(1){font-family:ui-monospace,monospace;color:#e6e8ee}td:nth-child(2){color:#8fb0ff;font-family:ui-monospace,monospace}td:nth-child(3){color:#9aa0b4}.n{background:#1b1e27;border-radius:8px;padding:10px 14px;margin:8px 0;color:#c8ccda}</style>',
'<h1>Schemat bazy (PostgreSQL) – szkic</h1><div class="n">Szkic na bazie obecnego spejs.db (24 tabele) + wielu userów i twórców. Każda tabela osobista ma <b>user_id</b>. Przepis ma <b>author_id</b>. Prywatne moduły przez <b>user_modules</b>. Nie ma tabeli plan_dnia (żyje na czacie). Wszystko do dyskusji.</div>']
n=0
for name,c,ts in G:
    out.append(f'<h2 style="--c:{c}">{e(name)}</h2><div class="g">')
    for t,desc,cols in ts:
        n+=1
        out.append(f'<div class="t" style="--c:{c}"><h3>{e(t)}</h3><p>{e(desc)}</p><table>'+''.join(f'<tr><td>{e(a)}</td><td>{e(b)}</td><td>{e(d)}</td></tr>' for a,b,d in cols)+'</table></div>')
    out.append('</div>')
out.append('<h2 style="--c:#fff">Główne relacje</h2><div class="n">users 1—N: user_settings, user_modules, meal_plan, food_log, recipe_ratings, pantry_items, prices, workouts, body_measurements, steps_log, supplements, outings<br>users(twórca) 1—N recipes, collections · collections N—M recipes (collection_recipes)<br>recipes 1—N recipe_ingredients N—1 products · recipes N—M tagi<br>meal_plan / food_log / recipe_ratings N—1 recipes · workouts 1—N workout_sets N—1 exercises · supplements 1—N supplement_log</div>')
open('schemat-bazy.html','w').write(''.join(out)); print(n,'tabel')

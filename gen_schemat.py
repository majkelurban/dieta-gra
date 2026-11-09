import html
G=[
("Konta i moduły","#6aa9ff",[
 ("users","konto; role: user / creator / admin",[("id","uuid PK",""),("email","citext UNIQUE",""),("display_name","text",""),("role","text","user|creator|admin"),("timezone","text","Europe/Warsaw"),("created_at","timestamptz","")]),
 ("user_goals","cele usera (dziś stałe w kodzie)",[("user_id","uuid PK FK→users",""),("kcal_cel","int","2000"),("bialko_cel_g","int","130"),("tluszcz_cel_g","int",""),("weglowodany_cel_g","int",""),("kroki_cel","int","7000"),("waga_cel_kg","numeric(5,1)","")]),
 ("user_modules","feature flags: wyjścia tylko u Majkla",[("user_id","uuid FK→users",""),("module","text","wyjscia|suplementy|trening|gra"),("enabled","bool","")]),
]),
("Katalog (wspólny + twórcy)","#7ee08f",[
 ("product_categories","mięso, nabiał, warzywa…",[("id","uuid PK",""),("nazwa","text","")]),
 ("products","produkt, wartości na 100 g",[("id","uuid PK",""),("owner_user_id","uuid FK→users NULL","NULL = globalny, inaczej prywatny"),("category_id","uuid FK",""),("nazwa","text",""),("kcal_100g","numeric",""),("bialko_100g","numeric",""),("tluszcz_100g","numeric",""),("weglowodany_100g","numeric",""),("blonnik_100g","numeric",""),("gestosc","numeric","g/ml"),("g_szt","numeric","gramy na sztukę"),("zrodlo / usda_opis","text",""),("jakosc","text","usda|szacunek")]),
 ("recipes","przepis; autor = user (twórca lub sam użytkownik)",[("id","uuid PK",""),("author_id","uuid FK→users","kto dodał"),("nazwa","text",""),("typ","text","śniadanie|obiad|kolacja|przekąska"),("porcje","text",""),("tekst_zrodlowy","text","oryginał (PDF)"),("zrodlo","text",""),("jakosc","text","dietetyczka|szacunek"),("uwagi","text",""),("visibility","text","private|collection|public"),("czas_min","int","")]),
("recipe_variants","wariant pod cel kcal (1600/1800/2000/2400); każdy przepis ma min. 1 (bazowy)",[("id","uuid PK",""),("recipe_id","uuid FK",""),("kcal_cel","int","UNIQUE z recipe_id"),("is_base","bool","wariant wzorcowy autora"),("origin","text","auto|manual"),("derived_from_id","uuid FK NULL","z którego przeliczony"),("kcal","numeric","cache z składników"),("bialko / tluszcz / weglowodany / blonnik","numeric","cache"),("status","text","draft|published")]),
 ("variant_ingredients","składniki wariantu (własne gramy każdego wariantu)",[("id","uuid PK",""),("variant_id","uuid FK",""),("product_id","uuid FK",""),("g","numeric","na porcję wariantu"),("szt","int",""),("tekst","text","oryginalna linia"),("scale_mode","text","linear|fixed (sól, przyprawy, olej nie skalują się liniowo)")]),
 ("recipe_steps","kroki jako rekordy",[("id","uuid PK",""),("recipe_id","uuid FK",""),("variant_id","uuid FK NULL","NULL = dla wszystkich wariantów"),("kolej","int",""),("tresc","text",""),("czas_min","int NULL","do timerów i czasu gotowania"),("aktywny","bool","true = stoisz przy garnku, false = czeka/piecze się")]),
 ("recipe_tags","tagi przepisu",[("recipe_id","uuid FK",""),("tag","text","PK razem")]),
 ("collections","jadłospis / pakiet twórcy (zamiast e-booka)",[("id","uuid PK",""),("creator_id","uuid FK→users",""),("nazwa","text",""),("opis","text",""),("cena_gr","int NULL","później: płatności"),("published","bool","")]),
 ("collection_recipes","przepisy w pakiecie",[("collection_id","uuid FK",""),("recipe_id","uuid FK",""),("kolej","int","")]),
]),
("Jedzenie użytkownika","#ffc46a",[
 ("meal_plan","plan na dni (dziś: plan)",[("id","uuid PK",""),("user_id","uuid FK",""),("data","date",""),("pora","text",""),("recipe_id","uuid FK",""),("variant_id","uuid FK NULL","wariant pod cel kcal"),("porcja","numeric","mnożnik, gdy brak wariantu")]),
 ("food_log","co zjedzone (dziś: dziennik)",[("id","uuid PK",""),("user_id","uuid FK",""),("data","date",""),("pora","text",""),("recipe_id","uuid FK NULL",""),("variant_id","uuid FK NULL",""),("nazwa","text",""),("porcja","numeric",""),("kcal / bialko / tluszcz / weglowodany","numeric","")]),
 ("recipe_ratings","oceny 1–10 dla autoplanera",[("user_id","uuid FK",""),("recipe_id","uuid FK","PK razem"),("ocena","int",""),("notka","text",""),("data","date","")]),
 ("pantry_items","spiżarnia",[("id","uuid PK",""),("user_id","uuid FK",""),("product_id","uuid FK NULL",""),("nazwa","text",""),("ilosc_g","numeric","zamiast tekstu"),("miejsce","text","lodówka|szafki|zamrażarka|przyprawy"),("termin","date",""),("notka","text","")]),
("shopping_lists","lista jako byt (dziś liczona w locie)",[("id","uuid PK",""),("user_id","uuid FK",""),("nazwa","text",""),("data_od / data_do","date",""),("status","text","open|done"),("created_at","timestamptz","")]),
 ("shopping_list_items","pozycje: z planu i ręczne",[("id","uuid PK",""),("list_id","uuid FK",""),("product_id","uuid FK NULL","NULL = pozycja ręczna"),("nazwa","text","dla ręcznych (np. sól)"),("potrzeba_g","numeric","suma z planu"),("spizarnia_g","numeric","odjęte"),("do_kupienia_g","numeric",""),("package_id","uuid FK NULL","ile opakowań"),("zrodlo","text","plan|manual"),("checked","bool",""),("sklep","text NULL",""),("cena_est","numeric NULL","z tabeli prices"),("notka","text","")]),
 ("shopping_item_sources","skąd pozycja (cebula x5 = które posiłki)",[("item_id","uuid FK",""),("meal_plan_id","uuid FK",""),("g","numeric","")]),
 ("product_packages","opakowania (serek 200 g, jajka 10 szt.)",[("id","uuid PK",""),("product_id","uuid FK",""),("nazwa","text",""),("g","numeric",""),("szt","int",""),("sklep","text NULL","")]),
 ("prices","ceny z paragonów",[("id","uuid PK",""),("user_id","uuid FK",""),("product_id","uuid FK NULL",""),("nazwa_paragon","text",""),("cena","numeric",""),("ilosc / jednostka","numeric / text",""),("data","date",""),("sklep","text",""),("promo","bool","")]),
]),
("Trening","#d58bff",[
 ("exercises","ćwiczenia",[("id","uuid PK",""),("owner_user_id","uuid FK NULL","NULL = globalne"),("nazwa","text",""),("serie","int",""),("zakres_powt","text",""),("jednostka","text","kg|min")]),
 ("workout_templates","szablony (FBW A/B…)",[("id","uuid PK",""),("user_id","uuid FK",""),("typ","text",""),("exercise_id","uuid FK",""),("kolej","int","")]),
 ("workouts","trening w danym dniu",[("id","uuid PK",""),("user_id","uuid FK",""),("data","date",""),("typ","text",""),("uwagi","text","")]),
 ("workout_sets","serie",[("id","uuid PK",""),("workout_id","uuid FK",""),("exercise_id","uuid FK",""),("nr","int",""),("ciezar","numeric",""),("powt","numeric","")]),
]),
("Postępy i grywalizacja","#ff8b8b",[
 ("body_measurements","waga i talia",[("user_id","uuid FK",""),("data","date","PK razem"),("kg","numeric(5,1)",""),("talia_cm","numeric(5,1)","raz w tygodniu")]),
 ("steps_log","kroki",[("user_id","uuid FK",""),("data","date","PK razem"),("kroki","int","")]),
 ("levels","progi poziomów (dziś w kodzie)",[("poziom","int PK",""),("xp_od","int",""),("nazwa","text","")]),
 ("quest_definitions","questy; owner NULL = globalny, inaczej twórca/prywatny",[("id","uuid PK",""),("owner_user_id","uuid FK NULL",""),("challenge_id","uuid FK NULL","wyzwanie twórcy"),("kod / nazwa / opis","text",""),("regula","jsonb","np. {typ:kroki,min:7000}"),("xp","int",""),("okres","text","daily|weekly|campaign"),("feature","text NULL","wymaga funkcji z plan_features")]),
 ("boss_definitions","bossowie (cel co 2 kg, tydzień, wyzwanie)",[("id","uuid PK",""),("owner_user_id","uuid FK NULL",""),("nazwa","text",""),("typ","text","waga|tydzien|wyzwanie"),("cel","jsonb",""),("nagroda_xp","int","")]),
 ("user_quests","zaliczone / aktywne questy",[("id","uuid PK",""),("user_id","uuid FK",""),("quest_id","uuid FK",""),("data","date",""),("status","text",""),("xp","int","")]),
 ("user_bosses","walki z bossami",[("id","uuid PK",""),("user_id","uuid FK",""),("boss_id","uuid FK",""),("start / koniec","date",""),("status","text",""),("postep","jsonb","")]),
 ("challenges","wyzwania twórcy (np. 30 dni z pakietem)",[("id","uuid PK",""),("creator_id","uuid FK→users",""),("collection_id","uuid FK NULL",""),("nazwa","text",""),("dni","int","")]),
 ("game_events","log zdarzeń: XP, bossy, nagrody",[("id","uuid PK",""),("user_id","uuid FK",""),("data","date",""),("typ","text","quest|boss|streak"),("xp","int",""),("meta","jsonb","")]),
]),
("Suplementy (checklista, bez porad)","#6fe0d0",[
 ("supplements","użytkownik sam wpisuje nazwę",[("id","uuid PK",""),("user_id","uuid FK",""),("nazwa","text","dowolny tekst"),("dawka","text","wolny tekst"),("pora","text","rano|obiad|wieczór")]),
 ("supplement_log","odznaczenia",[("user_id","uuid FK",""),("supplement_id","uuid FK",""),("data","date","PK razem")]),
]),
("Moduł prywatny Majkla (flaga 'wyjscia')","#aaaaaa",[
 ("outings","wyjścia z domu",[("id","uuid PK",""),("user_id","uuid FK",""),("data","date",""),("godz","time",""),("typ","text","osiedle|dalej|sklep|siłownia|inne"),("odczucie","text","spoko|lekko|ciężko|bardzo"),("gdzie / notka","text","")]),
 ("outing_ladder","drabinka wyzwań",[("id","uuid PK",""),("user_id","uuid FK",""),("nazwa","text",""),("opis","text",""),("done_at","date NULL","")]),
]),
("Później (monetyzacja)","#888",[
 ("plan_features","co daje plan (zamiast ifów w kodzie)",[("plan","text","PK razem"),("feature","text","autoplaner|wlasne_dni|pakiety|wlasne_questy"),("limit","int NULL","")]),
 ("subscriptions","premium",[("id","uuid PK",""),("user_id","uuid FK",""),("plan","text",""),("status","text",""),("okres_do","timestamptz","")]),
 ("purchases","zakup pakietu twórcy",[("id","uuid PK",""),("user_id","uuid FK",""),("collection_id","uuid FK",""),("kwota_gr","int",""),("data","timestamptz","")]),
]),
]
e=html.escape
out=['<!doctype html><html lang="pl"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Schemat bazy – apka</title><style>body{background:#12141a;color:#e6e8ee;font:14px system-ui,sans-serif;margin:0;padding:16px}h1{font-size:20px}h2{font-size:16px;margin:28px 0 10px;padding-left:10px;border-left:4px solid var(--c)}.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(330px,1fr));gap:12px}.t{background:#1b1e27;border:1px solid #2a2e3a;border-radius:8px;overflow:hidden}.t h3{margin:0;padding:8px 10px;font-size:14px;background:#232733;color:var(--c)}.t p{margin:0;padding:4px 10px 6px;color:#9aa0b4;font-size:12px}table{width:100%;border-collapse:collapse}td{padding:3px 10px;border-top:1px solid #262a36;vertical-align:top;font-size:12px}td:nth-child(1){font-family:ui-monospace,monospace;color:#e6e8ee}td:nth-child(2){color:#8fb0ff;font-family:ui-monospace,monospace}td:nth-child(3){color:#9aa0b4}.n{background:#1b1e27;border-radius:8px;padding:10px 14px;margin:8px 0;color:#c8ccda}</style>',
'<h1>Schemat bazy (PostgreSQL) – szkic</h1><div class="n">Szkic na bazie obecnego spejs.db (24 tabele) + wielu userów i twórców. Każda tabela osobista ma <b>user_id</b>. Przepis ma <b>author_id</b>. Prywatne moduły przez <b>user_modules</b>. Nie ma tabeli plan_dnia (żyje na czacie). ID wszędzie uuid (UUIDv7). Wersja 2: warianty kcal, kroki jako rekordy, listy zakupów jako byty, rozbudowana grywalizacja. Wszystko do dyskusji.</div>']
n=0
for name,c,ts in G:
    out.append(f'<h2 style="--c:{c}">{e(name)}</h2><div class="g">')
    for t,desc,cols in ts:
        n+=1
        out.append(f'<div class="t" style="--c:{c}"><h3>{e(t)}</h3><p>{e(desc)}</p><table>'+''.join(f'<tr><td>{e(a)}</td><td>{e(b)}</td><td>{e(d)}</td></tr>' for a,b,d in cols)+'</table></div>')
    out.append('</div>')
out.append('<h2 style="--c:#fff">Główne relacje</h2><div class="n">users 1—N: user_settings, user_modules, meal_plan, food_log, recipe_ratings, pantry_items, prices, workouts, body_measurements, steps_log, supplements, outings<br>users(twórca) 1—N recipes, collections · collections N—M recipes (collection_recipes)<br>recipes 1—N recipe_variants 1—N variant_ingredients N—1 products · recipes 1—N recipe_steps · recipes N—M tagi · shopping_lists 1—N shopping_list_items 1—N shopping_item_sources N—1 meal_plan<br>meal_plan / food_log / recipe_ratings N—1 recipes · workouts 1—N workout_sets N—1 exercises · supplements 1—N supplement_log</div>')
open('schemat-bazy.html','w').write(''.join(out)); print(n,'tabel')

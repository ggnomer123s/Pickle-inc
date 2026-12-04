"""Deterministically build the expansion catalog from growing and cooking profiles."""
import itertools
import json
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
old = json.loads((BASE / "data/catalog.json").read_text())
out = {}
rarities = ["Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Divine"]
families = [
    ("river", "Пойма", "River", "62976f", 1, 4, "wet"),
    ("orchard", "Сад", "Orchard", "86a65b", 1.12, 5, "fertile"),
    ("sand", "Песчаник", "Sandstone", "a9b666", .75, 3, "dry"),
    ("winter", "Иней", "Hoarfrost", "91c4cc", .87, 4, "sun"),
    ("fire", "Жаровня", "Ember", "cf744d", 1.20, 5, "dry"),
    ("cave", "Грот", "Grotto", "8779aa", .92, 6, "fertile"),
    ("dawn", "Рассвет", "Daybreak", "d7a25a", 1.02, 4, "sun"),
    ("mint", "Мята", "Mint", "78b9a5", .84, 5, "wet"),
    ("comet", "Комета", "Comet", "737eb2", .66, 3, "dry"),
    ("dune", "Бархан", "Dune", "c6a768", .91, 4, "fertile"),
    ("amber", "Янтарь", "Amber", "d6924f", 1.08, 5, "wet"),
    ("rain", "Ливень", "Rain", "528889", .93, 5, "sun"),
    ("silver", "Серебро", "Silver", "a3afa7", 1.09, 6, "dry"),
    ("reef", "Риф", "Reef", "5e9d8c", .82, 5, "wet"),
    ("moon", "Луна", "Moon", "9e86bb", 1.14, 6, "fertile"),
    ("moss", "Мох", "Moss", "788e54", .80, 4, "sun"),
    ("night", "Ночь", "Night", "765d8c", 1.26, 7, "wet"),
]
lines = [
    ("trail", "Тропа", "Trail", .78, 0, "e908"),
    ("veil", "Вуаль", "Veil", .89, 0, "e019"),
    ("pocket", "Карман", "Pocket", .67, -1, "e128"),
    ("twin", "Дуэт", "Duet", 1.22, 2, "e238"),
    ("harbor", "Приют", "Haven", 1.14, 1, "e328"),
    ("lark", "Жаворонок", "Lark", .93, 1, "e418"),
    ("atlas", "Атлас", "Atlas", 1.33, 3, "e518"),
    ("crown", "Венец", "Crown", 1.19, 0, "e618"),
    ("glass", "Стекло", "Glass", 1.10, 1, "e718"),
    ("ruby", "Рубин", "Ruby", 1.04, 1, "e818"),
]
conditions = {
    "wet": ["Полив усиливает качество.", "Watering improves quality."],
    "fertile": ["Удобрение увеличивает урожай.", "Fertilizer adds to the yield."],
    "dry": ["При сборе без полива даёт дополнительный плод.", "An unwatered harvest yields an extra fruit."],
    "sun": ["На солнце растёт быстрее.", "Grows faster in sunny weather."],
}
for crop_type, amount in [("cucumber", 150-len(old["crops"])), ("tomato", 99)]:
    dst = out.setdefault("crops", {})
    for n in range(amount):
        family = families[n % len(families)]
        line = lines[n // len(families)]
        key, ru, en, color, rate, base_yield, trait = family
        group, ru_group, en_group, line_rate, bonus, _ = line
        tier = min(6, n * 7 // amount)
        need = 5+n if crop_type == "cucumber" else 9+n
        tint = color if crop_type == "cucumber" else (
            "ce7057", "d77842", "d5a54f", "96486a", "b7424e", "ad6657", "b45569", "e18766",
            "a9546d", "ce8359", "ba7345", "bc4b56", "ec8563", "d0a652", "ba5c80", "cc624d", "a94957",
        )[n % len(families)]
        name = [ru+" · "+ru_group, en+" "+en_group]
        mode = "tomato" if crop_type == "tomato" else "garden"
        dst[f"{mode}_{key}_{group}"] = dict(
            name=name, description=conditions[trait], family=crop_type, trait=trait,
            rarity=rarities[tier], level=need, color=tint, pattern=(n + n//17) % 9,
            seconds=round((65+tier*285+n*5)*rate*line_rate),
            seed=9+n*3+tier*16, value=13+n*2+tier*20, yield_=max(2,base_yield+bonus),
            mutation_pool=(["orchard_"+key+"_"+str(tier%3), "amber_orchard"] if crop_type == "tomato" else ["giant","golden","ghost"]),
        )
    for spec in dst.values():
        if "yield_" in spec:
            spec["yield"]=spec.pop("yield_")
out["crops"]["glass_tomato"] = dict(name=["Стеклянный томат","Glass tomato"], description=["На разрезе виден отблеск теплицы.","A greenhouse glint hides within."], family="tomato", rarity="Secret", secret=True, trait="wet", level=1, color="acb7d7", seconds=1500, seed=350, value=415, pattern=8, mutation_pool=["orchard_moon_2"], **{"yield":6})
out["mutations"] = {}
for n in range(45):
    key, ru, en, color, _, _, _ = families[n%15]
    t=n//15
    title = [("След "+ru,"Trace of "+en),("Отблеск "+ru,en+" glint"),("Спираль "+ru,en+" spiral")][t]
    out["mutations"][f"orchard_{key}_{t}"] = dict(name=title, color=color, factor=1.16+.07*(n%5)+.28*t, family="tomato", yield_bonus=int(t==1), quality_bonus=3*(t+1))
out["mutations"]["amber_orchard"] = dict(name=["Садовый янтарь","Orchard amber"], color="e9af60", factor=2.3, family="tomato", yield_bonus=2, quality_bonus=3)
for spec in out["crops"].values():
    spec["mutation_pool"] = [m for m in spec["mutation_pool"] if m in out["mutations"] or m in old["mutations"]]
out["techniques"] = {}
methods = [
    ("brine","Рассол","Brine",.0,0),("dry","Вяление","Drying", .18,5),
    ("sauce","Соус","Sauce",.25,9),("paste","Паста","Paste",.36,12),
    ("ferment","Выдержка","Ferment",.32,8),("smoke","Копчение","Smoke",.30,10),
]
styles = [("base","классика","classic",0,0),("rapid","быстрая","quick",-.25,-4),("slow","бережная","gentle",.24,6),("craft","ремесленная","craft",.13,8),("reserve","резерв","reserve",.45,15)]
for i,(key,ru,en,mult,quality) in enumerate(methods):
    for j,(variant,r,e,mod,b) in enumerate(styles):
        out["techniques"][key+"_"+variant]=dict(name=[ru+" · "+r,en+" · "+e], method=key,
            speed=round(1+mult+mod,2), bonus=quality+b, level=1 if key=="brine" and j==0 else (7 if key in ["dry","sauce","paste"] else 4)+j*4,
            chapter=2 if key in ["dry","sauce","paste"] else 1)
vessels = [("mini","Малая банка","Small jar"),("reinforced","Усиленная банка","Reinforced jar"),("porcelain","Фарфор","Porcelain crock"),("cedar","Кедровая бочка","Cedar barrel"),("smoker","Коптильня","Smoker"),("dryer","Сушилка","Drying rack"),("kettle","Варочный котёл","Stockpot"),("press","Пресс","Paste press"),("reservoir","Резервуар","Reservoir"),("crystal","Кристальный сосуд","Crystal chamber"),("diamond","Алмазная банка","Diamond jar"),("quantum","Квантовая банка","Quantum jar")]
out["vessels"]={key:dict(name=[ru,en],capacity=3+i*2,seconds=34+i*8,bonus=2+i,level=2+i*3,cost=55+i*i*12,method={"dryer":"dry","kettle":"sauce","press":"paste","smoker":"smoke"}.get(key,"")) for i,(key,ru,en) in enumerate(vessels)}
out["recipes"]={}
herbs=[("dill","Укроп","Dill"),("bay","Лавр","Bay"),("ginger","Имбирь","Ginger"),("juniper","Можжевельник","Juniper"),("rose","Роза","Rose"),("garlic","Чеснок","Garlic"),("mustard","Горчица","Mustard"),("chili","Перец","Chili"),("honey","Мёд","Honey"),("lemon","Лимон","Lemon")]
for method,mru,men,_,_ in methods:
    for family,ru,en in [("cucumber","Огурец","Cucumber"),("tomato","Томат","Tomato")]:
        if family=="cucumber" and method in ("dry","sauce","paste"):
            continue
        for pair,(first,second) in enumerate(itertools.combinations(herbs,2)):
            if pair == 15:
                break
            ingredients=["water","vinegar",first[0],second[0]]
            out["recipes"][f"{method}_{family}_{pair}"]=dict(name=[f"{ru} · {mru} · {first[1]} и {second[1]}",f"{en} {men} · {first[2]} & {second[2]}"],
                mix=ingredients,family=family,method=method,bonus=4+pair%7,factor=round(1.68+pair*.025+(0.32 if method in ["paste","smoke"] else 0),2))
for method,mru,men,_,_ in methods:
    out["recipes"]["tomato_plain_"+method]=dict(name=["Томат · "+mru,"Tomato · "+men],mix=[],family="tomato",method=method,bonus=0,factor=1.42)
out["recipes"]["garden_duet"]=dict(name=["Дуэт грядок","Garden duet"],mix=["water","salt","rose"],family="tomato",method="brine",companion="cucumber",bonus=12,factor=2.3)
out["buyers"]={
    "baker":dict(name=["Мира · хозяйка пекарни","Mira · Baker"],factor=1.47,minimum=0,patience=4,level=1),
    "sauce_chef":dict(name=["Эмиль · повар томатной кухни","Emil · Sauce chef"],factor=1.55,minimum=0,patience=3,level=1),
}
out["events"]={"tomato_fair":dict(name=["Томатная ярмарка","Tomato fair"],seconds=240)}
themes=[
("garden","Классика","Classic","a8b982","839963","9f704f"),("wood","Лес","Woodland","8bac85","5c875a","775744"),("autumn","Осень","Autumn","daa872","b77658","925348"),("snow","Снег","Snowbound","cddfe0","93b3b7","667a83"),("zen","Японский сад","Zen garden","c2bca3","8d9c81","8c746a"),("cottage","Дача","Cottage","cbcb96","9baa68","967353"),("tropic","Тропики","Tropics","74baa1","4f9d86","8e725b"),("sand","Пустыня","Desert","e3bb80","c99c68","a7734f"),("castle","Средневековье","Medieval","a9b0ae","7f8f88","8a7a68"),("urban","Город","Urban","adb3b3","929b9a","807572"),("cave","Пещера","Cave","968fa1","746985","675371"),("space","Космос","Orbit","7983b5","626eab","55587e"),("moon","Луна","Lunar","bbbad0","9798b5","7c7e9c"),("neon","Неон","Neon lab","8688b0","6e779e","75548a"),("terminal","Терминал","Terminal","73957f","5a816c","50675b"),("crystal","Кристаллы","Crystal","a2bddd","828db8","766eb0"),("gold","Золото","Gilded","dab975","b68b51","9d7540"),("diamond","Алмазы","Diamond","b7d9db","8ebdc2","749da5"),("violet","Фиолетовый сад","Violet garden","b99ccc","9476ac","805d96"),("lavender","Лаванда","Lavender","c1a8c9","9787a9","806f92"),("rose","Розовый сад","Rose garden","d3a3a5","bd8888","987473"),("harbor","Бухта","Harbor","a8bfc3","739dae","707f8f"),("meadow","Луг","Meadow","c6c785","a3ad71","8c7a56"),("tea","Чайная долина","Tea valley","a4b79b","77967c","866f5c"),("tomato","Томатный двор","Tomato courtyard","d1a785","b7806a","956958")]
out["themes"]={key:dict(name=[ru,en],hills=h,land=l,bed=b,level=1 if n==0 else 2+n*2,cost=n*2,path=["cab077","bcb787","ccb08d","b2d0d5","d6ba98"][n%5]) for n,(key,ru,en,h,l,b) in enumerate(themes)}
out["secrets"]={}
secret_titles = {
 "town_mail":("Сургуч и штемпель","Wax and postmark"),"town_tools":("Хорошее лезвие","A fine edge"),"town_equipment":("Тихая механика","Quiet machinery"),"town_wholesale":("Ящики у дока","Crates at the docks"),"town_gems":("Камни в витрине","Gems in the window"),"town_research":("Пыльный журнал","Dusty notebook"),"town_park":("Скамейка и птицы","Bench and birds"),"town_orchard":("Сквозь стекло","Through the glass"),
 "trade_neighbor":("У соседнего стола","At the next table"),"trade_chef":("Место в меню","A place on the menu"),"trade_collector":("Редкая квитанция","Rare receipt"),"trade_archivist":("Уголок архива","Archive corner"),"trade_violet":("Подпись в бархате","Signature in velvet"),"trade_baker":("Хлеб и банка","Bread and a jar"),"trade_sauce_chef":("Ложка для Эмиля","A spoon for Emil"),
 "process_dry":("Тепло без спешки","Warmth without hurry"),"process_sauce":("Гладкий след","A smooth finish"),"process_paste":("Насыщенный вкус","Deep flavor"),"process_smoke":("У кедрового огня","By the cedar fire"),"process_ferment":("Дыхание банки","A breathing jar"),"process_brine":("Круги на рассоле","Ripples in brine"),
 "first_note":("Строчка под землёй","A line underground"),"fossil":("До первого сада","Before the first garden"),"empty_zone":("Чистый участок","Clean plot"),"four_zones":("Дальняя межа","The farther boundary"),"chest":("Старая защёлка","Old latch"),"spades":("Стойка лопат","Spade rack"),"echo":("Отклик рукоятки","Echo in the handle"),"duet":("Две половинки","Two halves"),"glass":("Тень в стекле","Shadow in the glass"),"first_tomato":("Первый румянец","First blush"),"tomato_circle":("Оживший павильон","A lively pavilion"),"cucumber_circle":("Круг огурцов","Cucumber circle"),"open_gate":("Ключ в кармане","Key in a pocket"),"fair":("Место для двоих","Room for two"),"order":("Обед у стены","Lunch by the wall"),"order_regular":("Столик как всегда","The usual table"),"ten_jars":("Полка до потолка","Shelf to the ceiling"),"one_hundred":("Звон ста крышек","A hundred lids"),"rare_sheet":("Зазубренная вкладка","A worn tab"),"twin_gardens":("Два ряда тропинок","Twin paths"),"evening_theme":("Сад без утра","Garden without morning"),"rainbow":("Коробка красок","A paintbox"),"arcade":("После работы","After hours"),"brine_record":("Стрелка замерла","Needle held still"),"lab_record":("Формула на салфетке","Formula on a napkin"),"double_machine":("Два механизма","Two mechanisms"),"reputation":("Человек из сада","The gardener"),"central_hall":("Знакомые окна","Familiar windows"),"moonfair":("Закат на ярмарке","Sunset at the fair"),"billionaire":("Большой ящик банка","A big bank drawer"),
}
for key,(ru,en) in secret_titles.items():
    asset_key=key if key.startswith(("town_","trade_","process_")) else "beyond_"+key
    out["secrets"][asset_key]=dict(name=[ru,en],secret=True)
(BASE / "data/beyond.json").write_text(json.dumps(out,ensure_ascii=False,indent=2)+"\n")

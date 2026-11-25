module Game
  # Boss names per goal theme (weak to strong, the last one is the finale), see /root/apka-mobilna/bossy-nazwy.md.
  module BossNames
    LOSE = [ "Leniwy Goblin", "Chrupiący Szczur", "Imp Podjadania", "Gnom Drugiego Śniadania", "Wiedźma Słodkich Bułek", "Troll Kanapowy", "Harpia Chipsów", "Upiór Wieczornej Przekąski", "Mimik Lodówki", "Ghul Fast-foodów", "Ogr Słodkich Pokus", "Bies Cukrowy", "Wąż Wymówek", "Minotaur Porcji XXL", "Wilkołak Północnej Kuchni", "Demon Pizzy", "Gorgona Wygody", "Hydra Podjadania", "Lisz Zastoju", "Wampir Energii", "Behemot Obżarstwa", "Smok Nocnej Lodówki", "Król Kanapowych Krain", "Władca Ociężałości", "Cień Dawnej Wagi" ].freeze
    GAIN = [ "Kruchy Szkielet", "Pyłowy Golem", "Kowalski Imp", "Kamienny Gargulec", "Rudy Troll", "Kowal Zgrzytów", "Żelazny Wilk", "Strażnik Kuźni", "Kamienny Golem", "Młotowy Ogr", "Stalowy Minotaur", "Żelazny Minotaur", "Bazaltowy Gigant", "Rycerz Ciężkich Płyt", "Wartownik Góry", "Kowal Ognia", "Tytan Sztangi", "Żelazny Smok", "Lawowy Behemot", "Strażnik Szczytu", "Pan Kuźni", "Król Pod Górą", "Kolos Ciężarów", "Smok Czerwonej Stali", "Władca Żelaza" ].freeze

    SEASONS = [ "Zimowy Wilk", "Lodowy Troll", "Roztopowy Bies", "Wiosenna Strzyga", "Leśny Utopiec", "Burzowy Gryf",
                "Letni Smok", "Skwarny Bazyliszek", "Jesienna Mgła", "Wiedźma Liści", "Listopadowy Kruk", "Zimowy Król" ].freeze

    module_function

    # `count` names spread evenly over the list; the last one is always the finale.
    def pick(mode, count)
      list = mode == "gain" ? GAIN : LOSE
      return [ list.last ] if count <= 1

      Array.new(count) { |i| list[(i * (list.size - 1).to_f / (count - 1)).round] }
    end
  end
end

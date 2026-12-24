-- data/garments.lua — Vêtements du chat trouvés dans les coffres (07/12/2026) : un par labyrinthe.
-- Chaque labyrinthe contient, dans un coffre libre, le prochain vêtement de cette liste que le chat
-- n'a pas encore trouvé : les bottes dans le 1er labyrinthe visité, le short dans le 2e, la veste dans le
-- 3e, le chapeau dans le 4e (quel que soit le chemin pris), etc. Un labyrinthe ne donne qu'un vêtement. Le chat porte tout de suite un
-- vêtement ramassé, puis dans tous les labyrinthes suivants et sur la carte (progression.garments).
-- L'ordre de la liste est aussi l'ordre de superposition sur le chat.
--   icon : l'objet qui sort du coffre ; layer : calques assets/gfx/cat_<animation>__<layer>.png
--   (générés par _sources/garments/make_<layer>.py), dessinés par-dessus le chat ;
--   protects : danger dont le vêtement protège (« piranha » : morsures sans effet ; « snake » : plus de
--   morsure de serpent ; « flame » : jets de flammes sans effet ; « scorpion_poison » : la piqûre du
--   scorpion fait toujours perdre un cœur, mais n'empoisonne plus ; « spikes » : pics et pièges à loup
--   sans effet ; « skeleton » : coups des squelettes sans effet) ;
--   layer_pad (calques plus hauts que le chat, ex. chapeau) : détecté à la hauteur de l'image.
--   speed : multiplie la vitesse du chat quand il le porte (casque d'armure, un peu lourd : 0,88).
--   escape_bonus : secondes en plus au compte à rebours de l'évasion (némès de pharaon : 30) ;
--   bonus_line : ce que dit le chat quand l'évasion commence.
--   lights : plus d'ombre dans les labyrinthes de ce monde, toute la carte dévoilée (épée lumineuse).
--   out / worn : ce que dit le chat à la sortie du coffre et au ramassage (bulle de BD).
--   world : monde du vêtement (17/12/2026, demande du développeur) : il n'est trouvé et porté que dans ce
--   monde (temples et carte) ; en arrivant dans le Souterrain, le chat n'a plus l'équipement de la
--   jungle, et le retrouve s'il y retourne. Absent : « jungle ».
-- Pour en ajouter un : une ligne ici + son script de conversion (planche du développeur).
return {
  -- Ordre revu le 17/12/2026 (demande du développeur) : bottes (1er), short (2e), veste (3e), chapeau (4e)
  { id = "boots", world = "jungle", name = "Bottes de randonnée", icon = "assets/gfx/garment_boots.png", layer = "boots",
    out = "Des bottes de randonnée sortent du coffre !",
    worn = "Des bottes de randonnée ! Je les enfile tout de suite.",
    protects = "piranha", blocked = "Ha ! Mes bottes me protègent des piranhas !" },
  { id = "short", world = "jungle", name = "Short d'aventurier", icon = "assets/gfx/garment_short.png", layer = "short",
    out = "Un short d'aventurier sort du coffre !",
    worn = "Un short d'aventurier ! Je le mets tout de suite.",
    protects = "snake", blocked = "Ha ! Mon short me protège des serpents !" },
  { id = "vest", world = "jungle", name = "Veste d'aventurier", icon = "assets/gfx/garment_vest.png", layer = "vest",
    out = "Une veste d'aventurier sort du coffre !",
    worn = "Une veste d'aventurier ! Je la mets tout de suite.",
    protects = "flame", blocked = "Ha ! Ma veste me protège des flammes !" },
  { id = "hat", world = "jungle", name = "Chapeau d'aventurier", icon = "assets/gfx/garment_hat.png", layer = "hat",
    out = "Un chapeau d'aventurier sort du coffre !",
    worn = "Un chapeau d'aventurier ! Je le mets tout de suite.",
    protects = "scorpion_poison", blocked = "Aïe ! Heureusement, mon chapeau me protège du venin !" },
  -- Souterrain (17/12/2026) : jambières d'armure médiévale, dans un coffre du 1er donjon visité
  { id = "greaves", world = "souterrain", name = "Jambières d'armure", icon = "assets/gfx/garment_greaves.png",
    layer = "greaves",
    out = "Des jambières d'armure sortent du coffre !",
    worn = "Des jambières d'armure ! Je les enfile tout de suite.",
    protects = "spikes", blocked = "Ha ! Mes jambières me protègent des pics !" },
  -- Souterrain (17/12/2026) : bras d'armure médiévale, dans un coffre du 2e donjon visité
  { id = "arms", world = "souterrain", name = "Bras d'armure", icon = "assets/gfx/garment_arms.png",
    layer = "arms",
    out = "Des bras d'armure sortent du coffre !",
    worn = "Des bras d'armure ! Je les enfile tout de suite.",
    protects = "skeleton", blocked = "Ha ! Ses coups rebondissent sur mes bras d'armure !" },
  -- Souterrain (18/12/2026) : plastron d'armure médiévale, dans un coffre du 3e donjon visité
  { id = "breastplate", world = "souterrain", name = "Plastron d'armure", icon = "assets/gfx/garment_breastplate.png",
    layer = "breastplate",
    out = "Un plastron d'armure sort du coffre !",
    worn = "Un plastron d'armure ! Je l'enfile tout de suite.",
    protects = "flame", blocked = "Ha ! Mon plastron me protège des flammes !" },
  -- Souterrain (18/12/2026) : casque d'armure médiévale, dans un coffre du 4e donjon visité. Aucune
  -- protection : il est lourd, le chat va un peu moins vite (speed).
  { id = "helmet", world = "souterrain", name = "Casque d'armure", icon = "assets/gfx/garment_helmet.png",
    layer = "helmet", speed = 0.88,
    out = "Un casque d'armure sort du coffre !",
    worn = "Un casque d'armure ! Je le mets… Il est un peu lourd, j'avance moins vite." },
  -- Souterrain (18/12/2026) : épée lumineuse, dans un coffre du 5e donjon visité. Le chat la tient à
  -- la main ; plus d'ombre, tout le labyrinthe est éclairé et dévoilé, mini-carte comprise.
  { id = "sword", world = "souterrain", name = "Épée lumineuse", icon = "assets/gfx/garment_sword.png",
    layer = "sword", lights = true,
    out = "Une épée lumineuse sort du coffre !",
    worn = "Une épée lumineuse ! Tout s'éclaire autour de moi !" },
  -- Égypte (21/12/2026, demande du développeur) : robe égyptienne dorée et bleue, dans un coffre du 1er
  -- temple d'Égypte visité. Le chat la porte tout de suite ; les jets de flammes ne lui font plus rien.
  { id = "robe", world = "egypte", name = "Robe égyptienne", icon = "assets/gfx/garment_robe.png",
    layer = "robe",
    out = "Une robe égyptienne dorée et bleue sort du coffre !",
    worn = "Une robe égyptienne ! Je l'enfile tout de suite… Les flammes ne me font plus peur !",
    protects = "flame", blocked = "Ha ! Ma robe égyptienne me protège des flammes !" },
  -- Égypte (21/12/2026, demande du développeur) : némès de pharaon (coiffe rayée bleu et or à cobra),
  -- dans un coffre du 2e temple d'Égypte visité. Porté tout de suite ; 30 secondes de plus pour
  -- s'échapper quand le labyrinthe s'écroule.
  { id = "nemes", world = "egypte", name = "Némès de pharaon", icon = "assets/gfx/garment_nemes.png",
    layer = "nemes", escape_bonus = 30,
    out = "Un némès de pharaon sort du coffre !",
    worn = "Un némès de pharaon ! Je le mets tout de suite… Avec lui, j'aurai 30 secondes de plus pour m'échapper !",
    bonus_line = "Mon némès de pharaon me donne 30 secondes de plus !" },
}

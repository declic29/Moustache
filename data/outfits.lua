-- data/outfits.lua — Tenues du chat gagnées pendant la partie (décision D30, Mission 09).
-- Elles se débloquent dès maintenant ; leur dessin sur le chat viendra avec les illustrations du
-- développeur (le menu pour les choisir : Mission 11).
-- condition : { kind = "hidden_temple", world = … } temple caché du monde réussi ;
--             { kind = "relics", count = n } n reliques trouvées en tout ;
--             { kind = "badge", world = … } monde terminé sans perdre une seule des 9 vies.
return {
  { id = "explorateur_jungle", name = "Explorateur de la jungle",
    condition = { kind = "hidden_temple", world = "jungle" } },
  { id = "chasseur_reliques", name = "Chasseur de reliques", condition = { kind = "relics", count = 3 } },
  { id = "pilleur_legende", name = "Pilleur de légende", condition = { kind = "relics", count = 6 } },
  { id = "neuf_vies_jungle", name = "Chat aux neuf vies (jungle)", condition = { kind = "badge", world = "jungle" } },
}

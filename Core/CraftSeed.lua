-- The Ashen Banner (WoW: Forever): the original game's recipes and materials.
-- Recipes are spell numbers, each written as the step from the one before in
-- base 36. They let a character's recipes be checked at login without opening
-- a profession window. New Forever recipes are added as members are scanned.

LeafVE.CraftSeed = {
  recipes = {
    [171] = "1sp.1.1.1.1.1.1.2.n5.1.1.1.1.1.1.1.b.16.61.1.1.1.1.1.1.1.ta.c2.1aj.1.6.ff.2.2.20.1.1.1.1.g1.1.4.4.az.2h4.1.1.1.1.1.3.1.1.2.1.3.1.1.1.1.4.1.3.1.1.1.1.vd.2hk.11m.a4.1.1.1.1.1.1.2.1.1.1.1.1.1.1.4.1.1.1.1.1.1.1.1.2.1i.1.1.1.1.3b1.mh.24.1sy.vf",
    [164] = "21w.1.1.1.1.1.1.1.1.2.2.1.1.1.1q.1.1.1.1.1.ad.1.1.4v.1.1.1.1.1.m.1.1.2.1.1.1.2.2.1.2.1.2.1.4a.1.1.1.1.1.1.1.2.1.1.1.1.1.1.1.1.3.2.2.2be.1.jj.1.1.1.54.bd.1.f9.b5.34.pv.2.1.4.2.2o.2.2.1.5.2.3.2.2.2.2.6.5.2.2.3.2.2.3.2.2.2.2.2.5.1.3.2.1.1.6.2.2.4.2.2.2.2.2.2.2.13z.59.h4.1.1mv.1.pc.1.1.1.1.is.1.ii.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.2.1l.1.1.2.1.1.1.1.9.1.2.1.1.67.1.1.2.5.5.1.1.3.2.1.1.1.1.1.227.1.1.1.es.in.1.1.2.e.7.7c.kw.ng.o7.1.3.1.3.1.1.1.b.2.1.kq.2na.1.2",
    [333] = "5q2.2.1.5.2.f.b.3.80.3.i.5.5.3.3.4.2.5.2.1q.2.2.2.4.493.2.13.2.17.l.g.2.j.7.7.2.1x.5.5.3.2.4.2.3.4.2.3.2.2.2.2.5.2.2.2.2.2.o.2.4.2.3.2.2.18.1c.l.2.5.e.5.5.c.a.e.5.3.8.7.a.2.e.2.2.2.2.2.2.2.2.1.9l.ea.2.1.lu.180.1.26j.1.1.1.1.1.1.1.1.1.3.3.1.1.1.2.1.1.1.1.1.1.1.1.f.1g8.mq.1.t5.1.1.1.1.1.zj.15.1.1.23b",
    [202] = "30v.1.3.2.3.2.1.1.1.1.2.1.1.1.1.1.1.2.1.1.1.2.1.2.1.1.1.1.1.1.1.1.1.1.1.2.1.1.1.1.2.1.5.1.1.1wv.r0.ml.2j.5.fg.ae.2.2k1.1.1.1.2.1.1.3.1.1.1.2.4.4.7.1.1.1.1.1.1.1.1.2.2j.1.1.1.10.1.3.1.1.3r.2.2.3.1.2.1.1.1.98.1jz.ad.5.31a.65.2.1.1.1.1.1.1.3.1.e.1.4.6.5.1.2.1mj.l8.2h.2.2.7h.1.1.1.1.1.6.1.1.1.1.1.e.x.9x.3.i.1xk.b9.1.1.2.1.1.1.1.1.1.1.1.e.1",
    [165] = "1np.3.1.5.1.1.1.1.1.1.1.1.1.1.1.js.o8.3.3.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.10.1.1.7q.1.vv.13d.15.1.1.1.bp.7.2.c.2.2.2.3.m5.1.1.a7.kg.1.1.2.2.1.3.2.2.2.1z.1.1.1.1.18.1.1.1.1.1.3.1.4.1.1.ze.5.3.9.8.2.2.5.2.2.5.4.2.2.9.2.2.2.4.2.2.2.2.2.2.2.2.2.2.2.19.2.9.2.f.3.3aw.2.36b.1.1.1.1.1.1.1.1.3.1.1.1.1.1.1.1.1.1.1.2.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.2.1.2.1.2.1.1.1.1.3.16t.1.1.5n.1.1.u8.as.ak.g.5e.1.1.3.1.1.7a.5t.8g.1.1.1.1.1.1.1.q8.1.7x.117",
    [197] = "1u9.1.1.2.3.1.1.1.1.1.2.2.1.1.3.fh.1.lz.2.1.1j.q.1.1.1.1.1.1.2.1.1.1.1.1.2.1.1.1.1.1.1.1.1.1.1.1.1.2.1.1.1.1.1.15.1.20e.4l.2.2.2.1.2.ps.1.5.1.3.6.4.6x.1.fw.2.g.6.7h.2.2.2.2.4.2.2.2.4.2.2.2.3.2.2.2.2.2.3.2.2i0.1.1.1.1.1.1.2.1.2.1.3.1.1.3.1.1.1.2.1.1.1.1.1.1.1.1.1.1.1.1.1.2.1.1.2.1.2.1.1.4v8.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.1.a.2.1.1.1.1.1.1.2.1.1.1.1.1.1.1.1.1.1.1.1.1.1.2u.ob.139.1.ug.mm.1i.1h.1.1.1.1.w.l4.1.1.1.1.1.1v6.1.1.8s.4.yr.1",
    [185] = "1yi.1.1.1.1.1.1.1.1.1.1.1.6u.fz.1.1.1.3.1.k.1.1.1.ja.1se.1.1.1.1.1.1.1.28.1.1.js.ey.1.1.1.1.20.1.be.a6.3.p6.2pn.26h.2.1.5.2.2.15.4.5.i.2.1rz.1.1.1.1.1.1.1.1.1.1u3.82.6b.1.v.109.1hu.zq.6y",
    [129] = "2iz.1.1.1.3l6.1.5.1.28p.1.60c.1.3z9",
  },
  -- { profession (0 for cloth), item, name }
  items = {
    { 182, 2447, "Peacebloom" }, { 182, 765, "Silverleaf" }, { 182, 2449, "Earthroot" }, { 182, 785, "Mageroyal" },
    { 182, 2450, "Briarthorn" }, { 182, 2452, "Swiftthistle" }, { 182, 3820, "Stranglekelp" }, { 182, 2453, "Bruiseweed" },
    { 182, 3355, "Wild Steelbloom" }, { 182, 3369, "Grave Moss" }, { 182, 3356, "Kingsblood" }, { 182, 3357, "Liferoot" },
    { 182, 3818, "Fadeleaf" }, { 182, 3821, "Goldthorn" }, { 182, 4625, "Firebloom" }, { 182, 8831, "Purple Lotus" },
    { 182, 8836, "Arthas' Tears" }, { 182, 8838, "Sungrass" }, { 182, 8839, "Blindweed" }, { 182, 8845, "Ghost Mushroom" },
    { 182, 8846, "Gromsblood" }, { 182, 13463, "Dreamfoil" }, { 182, 13464, "Golden Sansam" }, { 182, 13465, "Mountain Silversage" },
    { 182, 13466, "Plaguebloom" }, { 182, 13467, "Icecap" }, { 182, 13468, "Black Lotus" }, { 186, 2770, "Copper Ore" },
    { 186, 2771, "Tin Ore" }, { 186, 2775, "Silver Ore" }, { 186, 2772, "Iron Ore" }, { 186, 2776, "Gold Ore" },
    { 186, 3858, "Mithril Ore" }, { 186, 7911, "Truesilver Ore" }, { 186, 10620, "Thorium Ore" }, { 186, 11370, "Dark Iron Ore" },
    { 186, 2835, "Rough Stone" }, { 186, 2836, "Coarse Stone" }, { 186, 2838, "Heavy Stone" }, { 186, 7912, "Solid Stone" },
    { 186, 12365, "Dense Stone" }, { 186, 1529, "Jade" }, { 186, 1705, "Lesser Moonstone" }, { 186, 3864, "Citrine" },
    { 186, 7909, "Aquamarine" }, { 186, 7910, "Star Ruby" }, { 186, 12361, "Blue Sapphire" }, { 186, 12799, "Large Opal" },
    { 186, 12800, "Azerothian Diamond" }, { 186, 12363, "Arcane Crystal" }, { 186, 12364, "Huge Emerald" }, { 393, 2318, "Light Leather" },
    { 393, 2319, "Medium Leather" }, { 393, 4234, "Heavy Leather" }, { 393, 4304, "Thick Leather" }, { 393, 8170, "Rugged Leather" },
    { 393, 783, "Light Hide" }, { 393, 4232, "Medium Hide" }, { 393, 4235, "Heavy Hide" }, { 393, 8169, "Thick Hide" },
    { 393, 8171, "Rugged Hide" }, { 393, 8167, "Turtle Scale" }, { 393, 15417, "Devilsaur Leather" }, { 393, 15419, "Warbear Leather" },
    { 393, 17012, "Core Leather" }, { 356, 6290, "Brilliant Smallfish" }, { 356, 6289, "Raw Longjaw Mud Snapper" }, { 356, 787, "Slitherskin Mackerel" },
    { 356, 6303, "Raw Bristle Whisker Catfish" }, { 356, 6317, "Raw Loch Frenzy" }, { 356, 21071, "Raw Sagefish" }, { 356, 6361, "Raw Rainbow Fin Albacore" },
    { 356, 8365, "Raw Mithril Head Trout" }, { 356, 6362, "Raw Rockscale Cod" }, { 356, 13754, "Raw Glossy Mightfish" }, { 356, 13756, "Raw Summer Bass" },
    { 356, 13755, "Winter Squid" }, { 356, 13758, "Raw Redgill" }, { 356, 13759, "Raw Nightfin Snapper" }, { 356, 4603, "Raw Spotted Yellowtail" },
    { 356, 13889, "Raw Whitescale Salmon" }, { 356, 6358, "Oily Blackmouth" }, { 356, 6359, "Firefin Snapper" }, { 356, 13422, "Stonescale Eel" },
    { 0, 2589, "Linen Cloth" }, { 0, 2592, "Wool Cloth" }, { 0, 4306, "Silk Cloth" }, { 0, 4338, "Mageweave Cloth" },
    { 0, 14047, "Runecloth" }, { 0, 14256, "Felcloth" },
  },
}

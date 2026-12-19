# Medway Drive: plan for making each area real

This plan comes from open map and survey data plus open-licensed street photos.
Google Street View is not used: its terms don't allow this.

## What version 1.1.0 already does, everywhere on the map

| Source | What it gives the game |
|---|---|
| Environment Agency LIDAR, ground model (1 m composite, used at 5 m) | Real hills and valleys: the North Downs, the Great Lines, the river valley and the marshes. Roads follow the real ground. |
| Environment Agency LIDAR, surface model (used at 2.5 m) | Real heights for bridge decks (911 points measured) and buildings (85,868 of 98,220 measured: eaves and ridge). 191,393 real trees, each where the canopy is and at its measured height. |
| Ordnance Survey OpenMap Local (TQ) | 33,793 buildings that OpenStreetMap is missing. |
| OpenStreetMap (Kent extract, 18 Dec 2026) | Roads, names, lanes, one-way streets, bridges, the tunnel, land use, roof shapes and colours, wall colours, road surfaces. |
| Wikimedia Commons street photos (listed below) | Checking how places really look; the changes below. |

Changes made from the photos:

- Shop fronts along the town-centre shopping streets: 1,668 buildings.
- Rendered, painted and pebbledash walls as well as brick.
- Hipped roofs as well as gables.
- Paved surfaces where OpenStreetMap records them.

## Area by area: what the photos show and what to do next

| Area | The photos show | In the game now | Next step |
|---|---|---|---|
| Rochester High Street | Narrow street, block-paved carriageway, stone and timber-framed fronts, the Guildhall cupola, many small shops. | Paved surface, shop fronts, measured building heights. | Herringbone brick texture; Guildhall and Corn Exchange as hand-made models. |
| Rochester Castle and Cathedral | Square Norman keep, about 34 m; long cathedral with central tower and spire. | Measured heights from LIDAR. | Hand-made keep with corner turrets; cathedral roofs and spire. |
| Rochester Bridge | Iron arch road bridge beside the newer flat bridge and the rail bridges. | Decks at the measured heights, piers. | Arched side girders for the old bridge. |
| Strood | Retail park, Morrisons, the A2/A228 junctions. | Shop fronts on the shopping streets; big flat-roofed retail sheds. | Retail park car parks and signs. |
| Chatham High Street and the Pentagon | Painted and rendered three-storey fronts with big fascia signs; the Pentagon tower; Waterfront bus station. | Shop fronts, render colours, measured heights, so the Pentagon tower stands at its real height. | Pentagon and Mountbatten House as hand-made models. |
| Chatham Historic Dockyard | Long slip roofs, brick ropery, cranes. | Real heights for the covered slips from LIDAR. | Covered slip roof shape (curved); dockyard cranes. |
| Great Lines and Fort Amherst | Steep grass slopes and woods above Chatham; naval memorial; views over terraced streets. | Real slopes from LIDAR, real tree positions. | Naval memorial model; brick fort walls. |
| Medway Tunnel and Pier Road | Dual carriageway in a walled cutting; docks and cranes nearby. | Cutting, tube and portals at the real depth. | Portal buildings; dock cranes. |
| Gillingham High Street | Pedestrian street of rendered two-storey shops, slate hipped roofs, pebbledash side walls. | Shop fronts, render and pebbledash. | Pedestrian paving; Gillingham station. |
| Rainham | St Margaret's church tower; Station Road shops. | Measured church and tree heights. | Church tower model. |
| M2 Medway Viaduct | Two long concrete box-girder bridges side by side across the river. | Two decks at the measured height (about 36 m), piers. | Slimmer twin piers; the Channel Tunnel Rail Link bridge beside it. |
| Hoo St Werburgh | Village church with spire, old pubs, new estates. | Real terrain and trees. | Spire model. |
| Isle of Grain | Flat marshes, power station, the village and church. | Marsh terrain at true level, tidal mud. | Power station chimney site and jetties. |

Mapillary street photos would show every road, not just landmarks. To use them, create your own free Mapillary
access token at mapillary.com (Dashboard, Developers) and give it to me. Keys are yours to create.

## Photo references (Wikimedia Commons, newest first)

Each photo's page gives its author and licence.

### Rochester High Street
- [Horse trough - geograph.org.uk - 7661846](https://commons.wikimedia.org/wiki/File:Horse_trough_-_geograph.org.uk_-_7661846.jpg) (2022, CC BY-SA 2.0)
- [High St - geograph.org.uk - 7661848](https://commons.wikimedia.org/wiki/File:High_St_-_geograph.org.uk_-_7661848.jpg) (2022, CC BY-SA 2.0)
- [La Providence - geograph.org.uk - 7661845](https://commons.wikimedia.org/wiki/File:La_Providence_-_geograph.org.uk_-_7661845.jpg) (2022, CC BY-SA 2.0)
### Rochester Castle and Cathedral
- [Rochester, Kent, England, United Kingdom 45](https://commons.wikimedia.org/wiki/File:Rochester,_Kent,_England,_United_Kingdom_45.jpg) (2022, CC BY-SA 2.0)
- [Rochester Cathedral - geograph.org.uk - 6933913](https://commons.wikimedia.org/wiki/File:Rochester_Cathedral_-_geograph.org.uk_-_6933913.jpg) (2021, CC BY-SA 2.0)
- [Rochester Castle (4) - geograph.org.uk - 7071887](https://commons.wikimedia.org/wiki/File:Rochester_Castle_(4)_-_geograph.org.uk_-_7071887.jpg) (2021, CC BY-SA 2.0)
### Rochester Bridge
- [SB Kitty 8855](https://commons.wikimedia.org/wiki/File:SB_Kitty_8855.jpg) (2018, CC BY-SA 4.0)
- [SB Kitty 8860](https://commons.wikimedia.org/wiki/File:SB_Kitty_8860.jpg) (2018, CC BY-SA 4.0)
- [SB Kitty 8861](https://commons.wikimedia.org/wiki/File:SB_Kitty_8861.jpg) (2018, CC BY-SA 4.0)
### Strood town centre
- [Regan memorial in Strood, Kent](https://commons.wikimedia.org/wiki/File:Regan_memorial_in_Strood,_Kent.jpg) (2025, CC0)
- [Regan memorial in Strood, Kent (3)](https://commons.wikimedia.org/wiki/File:Regan_memorial_in_Strood,_Kent_(3).jpg) (2025, CC0)
- [Poundland (with Pep&Co) at Unit A1, Strood Retail Park, Kent, England, at night](https://commons.wikimedia.org/wiki/File:Poundland_(with_Pep%26Co)_at_Unit_A1,_Strood_Retail_Park,_Kent,_England,_at_night.jpg) (2025, CC BY-SA 4.0)
### Chatham town centre (Pentagon, Military Road)
- [Burgerman Serj's illuminated street food burger stand outside 165 High Street, Chatham, Kent, seen at night](https://commons.wikimedia.org/wiki/File:Burgerman_Serj%27s_illuminated_street_food_burger_stand_outside_165_High_Street,_Chatham,_Kent,_seen_at_night.jpg) (2025, CC BY-SA 4.0)
- [The prominent facade of the Sports Direct store located in the 167-171 High Street building in Chatham, Kent](https://commons.wikimedia.org/wiki/File:The_prominent_facade_of_the_Sports_Direct_store_located_in_the_167-171_High_Street_building_in_Chatham,_Kent.jpg) (2025, CC BY-SA 4.0)
- [Merlyn's Chicken fast food restaurant located at 173 High Street, Chatham, Kent, in the building formerly occupied by the Demelza Charity Shop](https://commons.wikimedia.org/wiki/File:Merlyn%27s_Chicken_fast_food_restaurant_located_at_173_High_Street,_Chatham,_Kent,_in_the_building_formerly_occupied_by_the_Demelza_Charity_Shop.jpg) (2025, CC BY-SA 4.0)
### Chatham Historic Dockyard
- [Fish ^ Chips at the Dockyard - geograph.org.uk - 8414406](https://commons.wikimedia.org/wiki/File:Fish_%5E_Chips_at_the_Dockyard_-_geograph.org.uk_-_8414406.jpg) (2026, CC BY-SA 2.0)
- [No 1 Smithery - geograph.org.uk - 8038453](https://commons.wikimedia.org/wiki/File:No_1_Smithery_-_geograph.org.uk_-_8038453.jpg) (2025, CC BY-SA 2.0)
- [No 3 Slip and No 4 Slip - geograph.org.uk - 8036537](https://commons.wikimedia.org/wiki/File:No_3_Slip_and_No_4_Slip_-_geograph.org.uk_-_8036537.jpg) (2025, CC BY-SA 2.0)
### Fort Amherst and the Great Lines
- [A view of Chatham’s skyline from the Great Lines](https://commons.wikimedia.org/wiki/File:A_view_of_Chatham%E2%80%99s_skyline_from_the_Great_Lines.jpg) (2025, CC0)
- [Empty signpost in the Great Lines Heritage Park, Chatham - 23 September 2025](https://commons.wikimedia.org/wiki/File:Empty_signpost_in_the_Great_Lines_Heritage_Park,_Chatham_-_23_September_2025.jpg) (2025, CC BY-SA 4.0)
- [A view of Chatham’s skyline from the Great Lines (2)](https://commons.wikimedia.org/wiki/File:A_view_of_Chatham%E2%80%99s_skyline_from_the_Great_Lines_(2).jpg) (2025, CC0)
### Medway Tunnel (Chatham Maritime)
- [Pier Road, Gillingham (Kent) (7)](https://commons.wikimedia.org/wiki/File:Pier_Road,_Gillingham_(Kent)_(7).jpg) (2025, CC0)
- [Pier Road, Gillingham (Kent) (6)](https://commons.wikimedia.org/wiki/File:Pier_Road,_Gillingham_(Kent)_(6).jpg) (2025, CC0)
- [Pier Road, Gillingham (Kent) (9)](https://commons.wikimedia.org/wiki/File:Pier_Road,_Gillingham_(Kent)_(9).jpg) (2025, CC0)
### Gillingham High Street
- [Flat-roofed commercial building with rendered facade, Gillingham, Kent, England](https://commons.wikimedia.org/wiki/File:Flat-roofed_commercial_building_with_rendered_facade,_Gillingham,_Kent,_England.jpg) (2025, CC BY-SA 4.0)
- [Flat-roofed and pitched-roof buildings with contrasting renders, Gillingham, Kent, England](https://commons.wikimedia.org/wiki/File:Flat-roofed_and_pitched-roof_buildings_with_contrasting_renders,_Gillingham,_Kent,_England.jpg) (2025, CC BY-SA 4.0)
- [Mercedes Sprinter panel van with refrigeration unit parked outside shops on King Street, Gillingham, Kent](https://commons.wikimedia.org/wiki/File:Mercedes_Sprinter_panel_van_with_refrigeration_unit_parked_outside_shops_on_King_Street,_Gillingham,_Kent.jpg) (2025, CC BY-SA 4.0)
### Rainham (Station Road / High Street)
- [St Margaret's Churchyard, Rainham - geograph.org.uk - 7898722](https://commons.wikimedia.org/wiki/File:St_Margaret%27s_Churchyard,_Rainham_-_geograph.org.uk_-_7898722.jpg) (2024, CC BY-SA 2.0)
- [St Margaret's Churchyard, Rainham - geograph.org.uk - 7898725](https://commons.wikimedia.org/wiki/File:St_Margaret%27s_Churchyard,_Rainham_-_geograph.org.uk_-_7898725.jpg) (2024, CC BY-SA 2.0)
- [Grave in St Margaret's Church, Rainham - geograph.org.uk - 7898715](https://commons.wikimedia.org/wiki/File:Grave_in_St_Margaret%27s_Church,_Rainham_-_geograph.org.uk_-_7898715.jpg) (2024, CC BY-SA 2.0)
### M2 Medway Viaduct
- [Looking towards the Medway Bridges - geograph.org.uk - 6933902](https://commons.wikimedia.org/wiki/File:Looking_towards_the_Medway_Bridges_-_geograph.org.uk_-_6933902.jpg) (2021, CC BY-SA 2.0)
- [River Medway - geograph.org.uk - 4469238](https://commons.wikimedia.org/wiki/File:River_Medway_-_geograph.org.uk_-_4469238.jpg) (2015, CC BY-SA 2.0)
- [Ringshill Farm, near Wouldham - geograph.org.uk - 1975752](https://commons.wikimedia.org/wiki/File:Ringshill_Farm,_near_Wouldham_-_geograph.org.uk_-_1975752.jpg) (2010, CC BY-SA 2.0)
### Hoo St Werburgh
- [The Chequers, Hoo St Werburgh - geograph.org.uk - 7225751](https://commons.wikimedia.org/wiki/File:The_Chequers,_Hoo_St_Werburgh_-_geograph.org.uk_-_7225751.jpg) (2022, CC BY-SA 2.0)
- [Sign for the Chequers, Hoo St Werburgh - geograph.org.uk - 7225752](https://commons.wikimedia.org/wiki/File:Sign_for_the_Chequers,_Hoo_St_Werburgh_-_geograph.org.uk_-_7225752.jpg) (2022, CC BY-SA 2.0)
- [Church Street, Hoo St Werburgh - geograph.org.uk - 7225754](https://commons.wikimedia.org/wiki/File:Church_Street,_Hoo_St_Werburgh_-_geograph.org.uk_-_7225754.jpg) (2022, CC BY-SA 2.0)
### Isle of Grain
- [St James Church, Grain - geograph.org.uk - 7656998](https://commons.wikimedia.org/wiki/File:St_James_Church,_Grain_-_geograph.org.uk_-_7656998.jpg) (2023, CC BY-SA 2.0)
- [Grain church - geograph.org.uk - 6046982](https://commons.wikimedia.org/wiki/File:Grain_church_-_geograph.org.uk_-_6046982.jpg) (2019, CC BY-SA 2.0)
- [The Hogarth Inn, Grain - geograph.org.uk - 5450233](https://commons.wikimedia.org/wiki/File:The_Hogarth_Inn,_Grain_-_geograph.org.uk_-_5450233.jpg) (2017, CC BY-SA 2.0)
### Walderslade

## Data credits

- Contains Environment Agency information © Environment Agency and/or database right. Open Government Licence v3.0.
- Contains OS data © Crown copyright and database right 2026. Open Government Licence v3.0.
- Map data © OpenStreetMap contributors. ODbL.
"""Generator 2 (0.2.125): Queensland Government vector data for Magnetic Island, from the state's open ArcGIS services
(spatial-gis.information.qld.gov.au, CC BY 4.0): roads and tracks, watercourses (with stream order), building
outlines, land parcels, populated places, reefs and shoals, marine infrastructure (jetties, breakwaters), land use.
Saved as GeoJSON (WGS84) in /home/claude/geo/vec/.  usage: python3 qld_vectors.py
"""
import json, os, time, urllib.request, urllib.parse
B = "https://spatial-gis.information.qld.gov.au/arcgis/rest/services/"
BOX = (146.745, -19.215, 146.915, -19.075)
OUT = "/home/claude/geo/vec"
LAYERS = {
    "roads": "Transportation/RoadsAndTracks/MapServer/10",
    "bridges": "Transportation/RoadsAndTracks/MapServer/22",
    "watercourse": "InlandWaters/WaterCoursesAndBodies/MapServer/33",
    "stream_order": "InlandWaters/WaterCoursesAndBodies/MapServer/37",
    "water_area": "InlandWaters/WaterCoursesAndBodies/MapServer/34",
    "swamp": "InlandWaters/WaterCoursesAndBodies/MapServer/25",
    "rockhole": "InlandWaters/WaterCoursesAndBodies/MapServer/21",
    "buildings": "Structure/BuildingsAndSettlements/MapServer/11",
    "building_pts": "Structure/BuildingsAndSettlements/MapServer/10",
    "built_up": "Structure/BuildingsAndSettlements/MapServer/30",
    "parcels": "PlanningCadastre/LandParcelPropertyFramework/MapServer/4",
    "places": "PlanningCadastre/LandParcelPropertyFramework/MapServer/15",
    "localities": "PlanningCadastre/LandParcelPropertyFramework/MapServer/19",
    "reefs": "Oceans/CoastalWaters/MapServer/14",
    "marine_pt": "Oceans/CoastalWaters/MapServer/11",
    "marine_ln": "Oceans/CoastalWaters/MapServer/12",
    "marine_ar": "Oceans/CoastalWaters/MapServer/13",
    "bays": "Oceans/CoastalWaters/MapServer/16",
    "landuse": "PlanningCadastre/LandUse/MapServer/0",
}


def query(path, offset):
    q = {"where": "1=1", "geometry": "%f,%f,%f,%f" % BOX, "geometryType": "esriGeometryEnvelope", "inSR": 4326,
         "spatialRel": "esriSpatialRelIntersects", "outFields": "*", "outSR": 4326, "f": "geojson",
         "resultOffset": offset, "resultRecordCount": 1000}
    url = B + path + "/query?" + urllib.parse.urlencode(q)
    for a in range(4):
        try:
            return json.loads(urllib.request.urlopen(url, timeout=120).read())
        except Exception as e:
            print("  retry", a, e); time.sleep(3)
    return {"features": []}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, path in LAYERS.items():
        feats, off = [], 0
        while True:
            d = query(path, off)
            fs = d.get("features", [])
            feats += fs
            if len(fs) < 1000 and not d.get("exceededTransferLimit") and not d.get("properties", {}).get("exceededTransferLimit"): break
            if not fs: break
            off += len(fs)
        json.dump({"type": "FeatureCollection", "features": feats}, open(os.path.join(OUT, name + ".geojson"), "w"))
        print("%-13s %5d features" % (name, len(feats)))


if __name__ == "__main__":
    main()

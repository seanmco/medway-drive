# West half of the old High Street and St Margaret's Banks, Rochester to Chatham (lm_sv_banks.gd): the raised pavement
# with its wall, steps, gate and railings, the terraces on it, the Bath Hard Lane viaduct, and the buildings opposite.
# Built on the mapped outlines, at heights read from the Environment Agency LIDAR. Run:
#   blender-launcher.exe --background --python sv_banks.py -- [group ...]
# Writes assets/models/sb_<group>.glb (the heaviest in parts, _2 and on) and _far.glb, sb_walk.glb (collision only) and sv_banks.json beside this file.
import sys, os, math, json, traceback
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import sb_kit as k
from sb_kit import Op, Frame

# centre line of the High Street (x, z), then heights along it by the centre line's x: the road, the raised pavement
CL = [-1452.3,521.6,-1441.6,529.1,-1436.1,533.1,-1430.7,537.2,-1425.2,541.2,-1419.8,545.2,-1414.4,549.5,-1408.9,553.8,-1403.4,558,-1398,562.3,-1393,566.3,-1387.9,570.4,-1382.9,574.4,-1377.8,578.5,-1372.8,582.5,-1368.1,586.4,-1363.4,590.4,-1358.6,594.3,-1353.9,598.3,-1351.6,600.1,-1348.1,602.7,-1343.2,607.7,-1338.2,612.6,-1332.6,616.6,-1327,620.6,-1321.3,624.5,-1315.7,628.5,-1309.5,633.7,-1303.9,638.3,-1297.5,643.2,-1293.2,646.3,-1288.8,649.4,-1282.7,653.3,-1278.4,656,-1274.2,658.6,-1267.8,662.2,-1261.5,665.9,-1255.1,669.5,-1249.8,672.2,-1244.4,674.9,-1238.7,677.6,-1233,680.3,-1227.3,683,-1222.1,685.1,-1216.8,687.1,-1211.6,689.2,-1203.9,691.8,-1198.6,693.6,-1193.3,695.3,-1187.1,697.2,-1180.8,699,-1174.6,700.9,-1171.1,701.8,-1165.1,703.5,-1159.2,705.3,-1153.2,707,-1146.4,708.9,-1139.5,710.8,-1132.7,712.7,-1125.9,714.4,-1119.1,716.2,-1112.2,717.9,-1105.4,719.6,-1100.5,720.9]
LO = [-1500,4.8,-1441.6,5.1,-1420,5.1,-1398,5.15,-1388,5.2,-1358,5.35,-1343,5.4,-1332,5.5,-1320,5.55,-1312,5.6,-1304,5.75,-1297.5,5.95,-1289,5.95,-1278,6.05,-1268,6.05,-1255,6.2,-1244,6.4,-1233,6.5,-1222,6.45,-1211,6.2,-1198,6,-1187,5.95,-1174,6,-1159,6.25,-1146,6.4,-1132,6.6,-1119,6.55,-1105,6.4,-1092,6.3]
UP = [-1446,5.4,-1441,5.75,-1434,6.2,-1429,6.4,-1418,6.95,-1406,7.25,-1394,7.65,-1383,8,-1370,8.1,-1345,8.1,-1339,7.95,-1329,7.6,-1318,7.3,-1312,7.1,-1308,6.85,-1304,6.6,-1300,6.4,-1293,6.45,-1288,6.7,-1282,7.2,-1277,7.55,-1262,7.65,-1241,7.7,-1236,7.3,-1229,6.95,-1221,6.95,-1213,7.25,-1207,7.5,-1197,7.85,-1186,8.05,-1176,8.05,-1158,8,-1145,7.85,-1130,7.6,-1117,7.3,-1109,6.95,-1104,6.7]
OUT = {
    138: [(-1388.4, 587.4), (-1385.6, 588.8), (-1388.5, 596.9), (-1390.6, 594.8), (-1395, 609.1), (-1397.5, 610.6), (-1403.4, 608.8), (-1404.2, 611.1), (-1406.7, 610), (-1406.1, 608), (-1407.2, 607.6), (-1405.1, 599), (-1404.1, 599.3), (-1398.4, 580.6), (-1394.4, 582.1), (-1393.4, 578.7), (-1387.1, 583.2), (-1387.5, 584.7)],
    139: [(-1403, 534.4), (-1398.4, 527.9), (-1384.8, 537.8), (-1389.9, 544), (-1396.1, 539.4)],
    140: [(-1396.3, 554.4), (-1394, 556), (-1386, 561.9), (-1385.9, 561.8), (-1376.9, 550.3), (-1375.9, 549), (-1381.9, 544.4), (-1386.9, 550.9), (-1389.2, 549.3), (-1391.6, 547.6)],
    141: [(-1403.1, 548.7), (-1403.5, 549.2), (-1396.3, 554.4), (-1391.6, 547.6), (-1398.5, 542.6)],
    142: [(-1405.5, 536.9), (-1398.1, 542.1), (-1398.5, 542.6), (-1403.1, 548.7), (-1410.1, 543.4), (-1409.8, 543)],
    143: [(-1403.1, 548.7), (-1410.1, 543.4), (-1409.8, 543), (-1405.5, 536.9), (-1403.4, 534.1), (-1403, 534.4), (-1396.1, 539.4), (-1398.1, 542.1), (-1398.5, 542.6)],
    144: [(-1438.6, 493), (-1452, 510.4), (-1422.8, 532.5), (-1404.6, 508.9), (-1409.9, 504.8), (-1412.4, 508), (-1428.3, 496), (-1430.6, 499.1)],
    146: [(-1472.4, 496), (-1469.1, 491.5), (-1470.9, 490.3), (-1467.6, 485.8), (-1464.4, 488.1), (-1461.8, 484.6), (-1459.1, 486.5), (-1458.8, 486.3), (-1449.8, 492.8), (-1459.2, 505.6)],
    147: [(-1540.5, 492.7), (-1544.1, 498.3), (-1538.4, 501.9), (-1535.4, 499)],
    148: [(-1534.4, 488.8), (-1540.5, 492.7), (-1535.4, 499), (-1531.6, 497.5)],
    149: [(-1529.2, 487.8), (-1534.4, 488.8), (-1531.6, 497.5), (-1528.4, 497.5)],
    150: [(-1524.9, 498.4), (-1521.9, 489.7), (-1529.2, 487.8), (-1528.4, 497.5)],
    159: [(-1282.7, 646.6), (-1284.3, 645.4), (-1288.2, 642.5), (-1299.8, 633.6), (-1307.9, 627.8), (-1305.8, 624.9), (-1304.9, 623.9), (-1303.4, 621.6), (-1295.3, 627.4), (-1289.3, 631.6), (-1283.2, 623), (-1293.1, 608.4), (-1288.3, 607.1), (-1279.4, 618.2), (-1270.1, 629.9), (-1272, 632.4), (-1280.4, 643.7)],
    160: [(-1307.5, 671.6), (-1302.2, 663.3), (-1300.4, 660.6), (-1296.9, 655.2), (-1291.1, 659), (-1294.3, 664.6), (-1295.4, 666.5), (-1295.7, 667.2), (-1298.5, 677.6), (-1302.1, 675), (-1300.5, 671), (-1302.4, 670), (-1304.8, 673.6)],
    161: [(-1325.8, 646.3), (-1321, 639.7), (-1316.6, 643), (-1321.4, 649.6)],
    162: [(-1338.6, 636.2), (-1333.3, 629.7), (-1329.3, 633.1), (-1334.5, 639.5)],
    163: [(-1333.3, 629.7), (-1338.6, 636.2), (-1342.8, 632.8), (-1337.3, 626.4)],
    164: [(-1325.8, 646.3), (-1330.3, 642.9), (-1325.3, 636.5), (-1321, 639.7)],
    165: [(-1316.6, 643), (-1316.4, 642.5), (-1311.9, 646.3), (-1312.9, 647.6), (-1317.2, 653.1), (-1321.7, 650), (-1321.4, 649.6)],
    166: [(-1334.5, 639.5), (-1329.3, 633.1), (-1325.3, 636.5), (-1330.3, 642.9)],
    167: [(-1344.4, 620.7), (-1337.3, 626.4), (-1342.8, 632.8), (-1344.4, 634.6), (-1349.1, 630.5), (-1346.2, 627.3), (-1347.8, 626.4)],
    168: [(-1335.1, 606), (-1331.8, 608.6), (-1330.4, 607), (-1327.4, 603.5), (-1329.1, 602.1), (-1326.4, 598.7), (-1328, 597.4), (-1330.8, 600.7)],
    169: [(-1339, 602.9), (-1335.1, 606), (-1330.8, 600.7), (-1332.9, 598.9), (-1329.1, 594.4), (-1330.8, 593), (-1331.5, 593.8)],
    170: [(-1358.7, 587.7), (-1348.3, 595.6), (-1339, 602.9), (-1331.5, 593.8), (-1332.6, 592.8), (-1329.3, 588.8), (-1333.3, 585.6), (-1337.5, 590.7), (-1339.8, 588.8), (-1341.1, 590.3), (-1343, 588.6), (-1345, 587.1), (-1340.2, 581.3), (-1344.5, 577.7), (-1347.1, 580.9), (-1349.3, 579.2), (-1352, 582.5), (-1353.4, 581.3)],
    171: [(-1349, 618.2), (-1348.8, 617.6), (-1344.4, 620.7), (-1347.8, 626.4), (-1350.9, 624.3), (-1351.2, 625), (-1352.9, 623.9)],
    172: [(-1352.3, 615.9), (-1349, 618.2), (-1352.9, 623.9), (-1356.5, 621.5)],
    173: [(-1356.2, 612.1), (-1351.9, 615.3), (-1352.3, 615.9), (-1356.5, 621.5), (-1356.8, 622), (-1361.5, 618.8)],
    174: [(-1360.4, 609), (-1356.2, 612.1), (-1361.5, 618.8), (-1365.7, 616)],
    175: [(-1364.2, 606.3), (-1360.4, 609), (-1365.7, 616), (-1369.1, 613.5), (-1368.3, 612.2)],
    176: [(-1370.1, 602.8), (-1368.4, 604), (-1367, 602.3), (-1363.1, 604.9), (-1364.2, 606.3), (-1368.3, 612.2), (-1371.8, 609.8), (-1371.6, 609.2), (-1373.7, 607.7)],
    177: [(-1382.1, 599.7), (-1383, 601), (-1373.7, 607.7), (-1370.1, 602.8), (-1368.9, 601), (-1378.3, 594.7)],
    178: [(-1385.8, 597.2), (-1384, 595), (-1384.6, 594.5), (-1382.7, 592), (-1382, 592.5), (-1380.9, 591.1), (-1377.5, 593.5), (-1378.3, 594.7), (-1382.1, 599.7)],
    179: [(-1410.8, 579.6), (-1411.9, 579.3), (-1411.6, 578.4), (-1412.1, 577), (-1414.3, 576.3), (-1415.4, 576.8), (-1415.7, 577.7), (-1416.5, 577.4), (-1416.4, 576.6), (-1416.9, 575.2), (-1419.2, 574.6), (-1421.2, 575.5), (-1421.4, 576.3), (-1422.3, 576), (-1425.4, 585.2), (-1413.5, 589)],
    180: [(-1452.7, 534.1), (-1457.8, 530.7), (-1463, 538.3), (-1469.1, 547.2), (-1464.1, 550.6), (-1459.6, 544.1)],
    181: [(-1452.7, 542.4), (-1448.8, 536.7), (-1452.7, 534.1), (-1459.6, 544.1), (-1456.7, 546.1), (-1453.7, 541.7)],
    182: [(-1431.2, 554.8), (-1436.7, 550.8), (-1440, 557), (-1441, 562.1), (-1437.8, 564.5)],
    183: [(-1429, 570), (-1421.9, 561.4), (-1431.2, 554.8), (-1437.8, 564.5), (-1443.4, 575.2), (-1441.1, 576.5), (-1435.3, 566), (-1431.6, 568.6), (-1433.1, 571.3), (-1431.6, 571.8), (-1430.3, 569.3)],
    184: [(-1398.4, 580.6), (-1410, 576.9), (-1410.8, 579.6), (-1413.5, 589), (-1415.2, 594.7), (-1405.1, 599), (-1404.1, 599.3)],
    185: [(-1362.2, 584.8), (-1358.7, 587.7), (-1353.4, 581.3), (-1355.5, 579.6), (-1351.6, 574.9), (-1353, 573.7), (-1357.1, 578.6)],
    186: [(-1366.2, 581.5), (-1362.2, 584.8), (-1357.1, 578.6), (-1359.2, 577), (-1355.2, 572.2), (-1357.2, 570.6), (-1361.1, 575.3)],
    187: [(-1369.9, 578.6), (-1366.2, 581.5), (-1361.1, 575.3), (-1363, 573.7), (-1357.3, 566.9), (-1359.1, 565.5)],
    188: [(-1373.1, 576), (-1371.3, 573.7), (-1362.5, 562.8), (-1359.1, 565.5), (-1369.9, 578.6)],
    189: [(-1385.9, 561.8), (-1371.3, 573.7), (-1362.5, 562.8), (-1368.5, 558.2), (-1368.1, 557.7), (-1372.2, 554.6), (-1371.9, 554.2), (-1376.9, 550.3)],
    191: [(-1265, 674.8), (-1254.7, 680.2), (-1261.7, 695.5), (-1264, 694.5), (-1262.1, 688.6), (-1263.6, 687.8), (-1264.8, 694.1), (-1267.9, 693.2), (-1268, 692.3), (-1267, 679.7)],
    192: [(-1238.7, 688.4), (-1231.6, 692.3), (-1235.7, 707.9), (-1244.9, 704.5), (-1244.7, 703.2)],
    193: [(-1247.8, 683.9), (-1238.7, 688.4), (-1244.7, 703.2), (-1254, 698.9)],
    194: [(-1247.8, 683.9), (-1254, 698.9), (-1255.6, 702.7), (-1263.2, 698.7), (-1261.7, 695.5), (-1254.7, 680.2)],
    195: [(-1270.2, 671.9), (-1265, 674.8), (-1267, 679.7), (-1268, 692.3), (-1271.7, 690.9), (-1270.3, 684.4), (-1274.8, 681.8)],
    196: [(-1281.7, 682.6), (-1275.4, 668.7), (-1270.2, 671.9), (-1274.8, 681.8), (-1276.7, 680.9), (-1278.6, 684.4)],
    197: [(-1279.4, 665.8), (-1276, 667.8), (-1276.2, 668.3), (-1280, 675.7), (-1281.9, 675), (-1283.5, 678.8), (-1281.5, 680), (-1283.2, 683.7), (-1287, 681.9), (-1285.2, 677.9)],
    198: [(-1289.7, 666.9), (-1287, 662.2), (-1285.4, 663.1), (-1285.2, 662.3), (-1279.4, 665.8), (-1285.2, 677.9), (-1289.4, 675.9), (-1287.2, 670.8), (-1288.5, 670.2), (-1287.4, 668.2)],
    199: [(-1291.1, 659), (-1291, 658.8), (-1287.4, 661), (-1291.6, 668.7), (-1295.4, 666.5), (-1294.3, 664.6)],
    200: [(-1107.2, 731.2), (-1098.5, 732.8), (-1101.5, 754.2), (-1105.7, 753.4), (-1105, 745.2), (-1109.5, 744.6)],
    201: [(-1143.5, 749.3), (-1147.8, 748.2), (-1146.7, 744), (-1146.3, 742.4), (-1145.1, 742.7), (-1143.7, 737.2), (-1141, 726.3), (-1136.5, 727.5), (-1135.2, 722.3), (-1129.3, 723.7), (-1132.6, 736.6), (-1133.8, 736.3), (-1137.5, 750.8)],
    211: [(-1154.3, 719.6), (-1153.9, 717.9), (-1143.7, 720.2), (-1149, 743.5), (-1151.4, 742.9), (-1153.1, 750.7), (-1161, 749)],
    212: [(-1183.9, 710.2), (-1178.9, 711.2), (-1181.8, 723.2), (-1186.7, 724.6), (-1188.8, 736.2), (-1192.8, 728.6), (-1191.5, 728.9), (-1190.5, 724.4), (-1191.4, 724), (-1190.3, 720.1)],
    213: [(-1192.2, 709.7), (-1183.9, 710.2), (-1190.3, 720.1), (-1194, 719.1)],
    214: [(-1199.4, 707.4), (-1192.7, 709.5), (-1194.8, 721.5), (-1199.4, 720.1), (-1200, 721.9), (-1201.6, 721.4), (-1201, 718.1), (-1199.5, 711.5), (-1200.4, 711.2)],
    215: [(-1199.4, 707.4), (-1203.9, 705.9), (-1207.9, 704.6), (-1209.5, 710.4), (-1205.4, 711.7), (-1205.9, 714.1), (-1201, 718.1), (-1199.5, 711.5), (-1200.4, 711.2)],
    222: [(-1237.4, 540.4), (-1206.5, 572.9), (-1231.6, 596.5), (-1243.5, 583.9), (-1230.8, 572), (-1249.9, 552)],
    223: [(-1212.3, 603.8), (-1193.8, 631.4), (-1214, 644.7), (-1219.7, 636.3), (-1214.2, 632.7), (-1227, 613.5)],
    252: [(-1094.7, 752.1), (-1093.4, 752.4), (-1093.2, 751.5), (-1090.1, 752.2), (-1090.5, 753.7), (-1088.9, 754.2), (-1089.1, 755.8), (-1086.7, 756.5), (-1085, 748.2), (-1084.7, 746.4), (-1082.5, 735.6), (-1089.7, 734.2), (-1090.8, 734.9), (-1093, 744.5), (-1093.9, 748.5)],
    264: [(-1521.9, 489.7), (-1520.9, 488.2), (-1507.4, 495.1), (-1513.5, 507.1), (-1515.5, 506.2), (-1518.8, 512.5), (-1524.5, 509.8), (-1521.3, 501.9), (-1523, 501), (-1525.7, 507.5), (-1527.9, 506.4), (-1524.9, 498.4)],
    265: [(-1506.1, 497.3), (-1499.2, 500.7), (-1504.7, 514), (-1504.3, 515.7), (-1493.7, 521), (-1492.1, 520.5), (-1487.1, 509.4), (-1479.2, 513.1), (-1491.6, 541.5), (-1500.1, 537.5), (-1499.7, 535.9), (-1514.1, 529.3), (-1514.6, 530.5), (-1521, 527.9), (-1513.1, 511.6)],
    505: [(-1270.9, 653.8), (-1267.1, 656.1), (-1267, 656.8), (-1267.7, 657.3), (-1271.4, 655), (-1271.6, 654.2)],
    619: [(-1245.8, 658.7), (-1239.3, 640.5), (-1237.2, 646.3), (-1235.4, 650.8), (-1230.8, 660.9), (-1228.1, 666.6), (-1228, 667.1), (-1227.6, 668), (-1226.2, 671.8), (-1224.8, 675.5), (-1223, 679.4), (-1225.3, 678.2), (-1229.3, 676.3), (-1234.7, 673.7), (-1238.3, 672), (-1239, 670.7), (-1239.7, 669.8), (-1240.1, 669.2), (-1240.4, 668.7), (-1241.1, 666.7), (-1241.7, 665.3), (-1242.3, 664.1), (-1242.8, 663.5), (-1243.2, 663.1), (-1244, 662.1), (-1244.5, 661.3)],
    634: [(-1265.6, 626.1), (-1250.6, 615.2), (-1246.2, 624.6), (-1245.5, 626.1), (-1245.2, 626.8), (-1244.3, 630), (-1243.9, 631.1), (-1243.4, 632.3), (-1242.7, 633.8), (-1249.6, 651), (-1250.9, 651.6), (-1259.6, 636.5)],
    635: [(-1214.7, 691.9), (-1211.6, 693), (-1212.2, 694.4), (-1215.2, 693.2)],
    724: [(-1532.9, 503.4), (-1540.3, 505), (-1537.1, 517.7), (-1530.1, 516.1), (-1530.6, 513.5), (-1528.7, 512.9), (-1529.9, 507.8), (-1531.8, 508.2)],
    812: [(-1562.4, 507.8), (-1552.2, 546.2), (-1564.1, 549.3), (-1566.9, 537.8), (-1584.7, 542.2), (-1587.9, 529.7), (-1567.5, 524.2), (-1571.4, 510.1)],
}

def prof(t, x):
    if x <= t[0]:
        return t[1]
    for i in range(2, len(t), 2):
        if x <= t[i]:
            a = (x - t[i - 2]) / (t[i] - t[i - 2])
            return t[i - 1] + a * (t[i + 1] - t[i - 1])
    return t[-1]


PT = [(CL[i], CL[i + 1]) for i in range(0, len(CL), 2)]
SS = [0.0]
for _a, _b in zip(PT, PT[1:]):
    SS.append(SS[-1] + math.hypot(_b[0] - _a[0], _b[1] - _a[1]))
_N = []
for _i in range(len(PT)):
    _p, _q = PT[max(0, _i - 1)], PT[min(len(PT) - 1, _i + 1)]
    _l = math.hypot(_q[0] - _p[0], _q[1] - _p[1])
    _N.append((-(_q[1] - _p[1]) / _l, (_q[0] - _p[0]) / _l))


def st(s):
    """Centre line at s: x, z, south normal x, z."""
    s = min(max(s, 0.0), SS[-1])
    for i in range(1, len(SS)):
        if s <= SS[i] + 1e-9:
            t = (s - SS[i - 1]) / (SS[i] - SS[i - 1])
            m = lambda a, b: a + (b - a) * t
            n = (m(_N[i - 1][0], _N[i][0]), m(_N[i - 1][1], _N[i][1]))
            l = math.hypot(*n)
            return m(PT[i - 1][0], PT[i][0]), m(PT[i - 1][1], PT[i][1]), n[0] / l, n[1] / l


def P(s, d):
    x, z, a, b = st(s)
    return (x + a * d, z + b * d)


def sx(x):
    """s of the centre line at x."""
    for i in range(1, len(PT)):
        if x <= PT[i][0]:
            return SS[i - 1] + (SS[i] - SS[i - 1]) * (x - PT[i - 1][0]) / (PT[i][0] - PT[i - 1][0])
    return SS[-1]


def lo(s):
    return prof(LO, st(s)[0])


def up(s):
    return prof(UP, st(s)[0])


def near_s(g):
    """s and signed offset (south +) of a game point."""
    best = (1e9, 0, 0)
    for i in range(1, len(PT)):
        a, b = PT[i - 1], PT[i]
        dx, dz = b[0] - a[0], b[1] - a[1]
        l2 = dx * dx + dz * dz
        t = min(1, max(0, ((g[0] - a[0]) * dx + (g[1] - a[1]) * dz) / l2))
        q = (g[0] - a[0] - dx * t, g[1] - a[1] - dz * t)
        r = math.hypot(*q)
        if r < best[0]:
            best = (r, SS[i - 1] + (SS[i] - SS[i - 1]) * t, math.copysign(r, -q[0] * dz + q[1] * dx))
    return best[1], best[2]


def hit(s, side, d0, d1, ids):
    """Distance from the centre line to the first building on that side, or None."""
    a, b = P(s, side * d0), P(s, side * d1)
    best = None
    for i in ids:
        r = OUT[i]
        for p, q in zip(r, r[1:] + r[:1]):
            rx, rz, ex, ez = b[0] - a[0], b[1] - a[1], q[0] - p[0], q[1] - p[1]
            den = rx * ez - rz * ex
            if abs(den) < 1e-9:
                continue
            t = ((p[0] - a[0]) * ez - (p[1] - a[1]) * ex) / den
            u = ((p[0] - a[0]) * rz - (p[1] - a[1]) * rx) / den
            if 0 <= t <= 1 and 0 <= u <= 1:
                d = d0 + (d1 - d0) * t
                best = d if best is None else min(best, d)
    return best


# ------------------------------------------------------------------ collision, kept apart from what is drawn
WALK = []


def col(*pts):
    """A collision face; points (game x, z, height)."""
    if not k.FAR:
        WALK.append([(p[0], -p[1], p[2]) for p in pts])


def gf(mat, *pts):
    """A drawn face; points (game x, z, height), anticlockwise from outside."""
    k.face(mat, [k.wpt(*p) for p in pts])


def solid(ring, z0, z1):
    n = len(ring)
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        col((*a, z0), (*b, z0), (*b, z1), (*a, z1))


SOUTH = [180, 181, 182, 183, 179, 184, 138, 178, 177, 176, 175, 174, 173, 172, 171, 167, 163, 162, 166, 164, 161, 165, 160, 199, 198, 197,
         196, 195, 191, 194, 193, 192, 215, 214, 213, 212, 211, 201, 200]
OUT["nf"] = [(-1331.6, 608.7), (-1308.1, 627.7), (-1301.8, 619.9), (-1325.3, 600.9)]          # flats newer than the map
NORTH = ["nf", 146, 144, 142, 143, 141, 140, 189, 188, 187, 186, 185, 170, 169, 168, 159, 619, 505]
W = 5.2                    # the wall's face, south of the centre line


def ground(mat, s, tone=0.5):
    x, z, a, b = st(s)
    return (mat, (b * 0.5 + 0.5, -a * 0.5 + 0.5, tone, 1.0))       # the street's direction (east), for the paving shaders


def strip(mat, sa, sb, d0, d1, ha, hb, tone=0.5, walk=True):
    a, b, c, d = P(sa, d0), P(sb, d0), P(sb, d1), P(sa, d1)
    if d1 < d0:
        a, b, c, d = d, c, b, a
    # seen from above, north side first: anticlockwise in the kit's axes is d, c, b, a
    gf(ground(mat, (sa + sb) / 2, tone), (*d, ha), (*c, hb), (*b, hb), (*a, ha))
    if walk:
        col((*a, ha), (*b, hb), (*c, hb), (*d, ha))


def stations(s0, s1, step=4.0, extra=()):
    n = max(1, round((s1 - s0) / step))
    out = {s0 + (s1 - s0) * i / n for i in range(n + 1)}
    out |= {e for e in extra if s0 < e < s1}
    out = sorted(out)
    return [s for i, s in enumerate(out) if i == 0 or s - out[i - 1] > 0.05]


GOLD = "#a8803a"
URN = "#cdb98c"
IRON = "#17181a"


def panel(p, q, hp, hq, urn=True, ring=True, last=False, h=1.18):
    """One railing panel from p to q (game x, z) standing on heights hp, hq."""
    L = math.hypot(q[0] - p[0], q[1] - p[1])
    F = Frame(p, q, (p[0] + (q[1] - p[1]), p[1] - (q[0] - p[0])), hp)
    r = lambda x: (hq - hp) * x / L
    col((*p, hp - 0.1), (*q, hq - 0.1), (*q, hq + 1.1), (*p, hp + 1.1))
    ends = [0.0] + ([L] if last else [])
    for x in ends:
        z = r(x)
        F.box(IRON, x - 0.026, x + 0.026, z - 0.05, z + h + 0.05, 0.026, 0.026, "FKLRT", always=True)
        if urn and not k.FAR:
            for z0, z1, r0, r1, c in ((0.05, 0.1, 0.022, 0.026, IRON), (0.1, 0.13, 0.034, 0.05, URN), (0.13, 0.2, 0.05, 0.066, URN), (0.2, 0.23, 0.072, 0.072, URN), (0.23, 0.28, 0.064, 0.034, URN), (0.28, 0.31, 0.02, 0.012, URN)):
                F.cyl(c, x, 0, z + h + z0, z + h + z1, r0, r1, 8, z1 in (0.23, 0.31))       # a rounded cup with its lid
    for z in ((h - 0.02, h - 0.24, 0.1) if ring else (h - 0.02, 0.1)):
        t = 0.02
        for yy, sg in ((-t, 1), (t, -1)):
            pts = [(0, yy, z), (L, yy, z + r(L)), (L, yy, z + 0.035 + r(L)), (0, yy, z + 0.035)]
            F.f(IRON, pts if sg > 0 else pts[::-1])
        F.f(IRON, [(0, -t, z + 0.035), (L, -t, z + 0.035 + r(L)), (L, t, z + 0.035 + r(L)), (0, t, z + 0.035)])
    gap = 0.135 if not k.FAR else 0.4
    n = max(2, round(L / gap))
    top = h - 0.24 if ring else h - 0.02
    for i in range(1, n):
        x, w = L * i / n, 0.0095 if not k.FAR else 0.02
        z = r(x)
        for yy, sg in ((-w, 1), (w, -1)):
            a = [(x - w, yy, z + 0.1), (x + w, yy, z + 0.1), (x + w, yy, z + top), (x - w, yy, z + top)]
            F.f(IRON, a if sg > 0 else a[::-1])
        if not k.FAR:
            F.f(IRON, [(x - w, w, z + 0.1), (x - w, -w, z + 0.1), (x - w, -w, z + top), (x - w, w, z + top)])
            F.f(IRON, [(x + w, -w, z + 0.1), (x + w, w, z + 0.1), (x + w, w, z + top), (x + w, -w, z + top)])
    if ring and not k.FAR:
        x, z = L / 2, r(L / 2) + h - 0.115
        m = 12
        for i in range(m):
            a, b = 2 * math.pi * i / m, 2 * math.pi * (i + 1) / m
            for r0, r1, c, yy in ((0.068, 0.088, GOLD, 0.017),):
                v = [(x + r0 * math.cos(a), z + r0 * math.sin(a)), (x + r1 * math.cos(a), z + r1 * math.sin(a)), (x + r1 * math.cos(b), z + r1 * math.sin(b)), (x + r0 * math.cos(b), z + r0 * math.sin(b))]
                F.f(c, [(u, -yy, w) for u, w in v])
                F.f(c, [(u, yy, w) for u, w in v[::-1]])


def rails(s0, s1, d, urn=True, ring=True, step=1.9, h=1.18, hf=None):
    hf = hf or up
    n = max(1, round((s1 - s0) / step))
    ss = [s0 + (s1 - s0) * i / n for i in range(n + 1)]
    for i, (a, b) in enumerate(zip(ss, ss[1:])):
        panel(P(a, d), P(b, d), hf(a) + 0.06, hf(b) + 0.06, urn, ring, i == n - 1, h)


def column(g, y, h=3.6, swan=False):
    """A black cast lamp column with a four-sided lantern."""
    F = Frame(g, (g[0] + 1, g[1]), (g[0], g[1] - 1), y)
    F.cyl(IRON, 0, 0, 0, 0.7, 0.13, 0.1, 8, always=True)
    F.cyl(IRON, 0, 0, 0.7, h, 0.055, 0.045, 6, always=True)
    F.beam(IRON, (-0.35, 0, h - 0.35), (0.35, 0, h - 0.35), 0.035)
    r, zb, zt = 0.2, h, h + 0.5
    c = lambda q, z: [(q * i, q * j, z) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    a, b, t, e = c(r * 0.6, zb), c(r, zt), c(r * 1.2, zt), c(0.05, zt + 0.22)
    for i in range(4):
        j = (i + 1) % 4
        F.f("rc_lamp", [a[i], a[j], b[j], b[i]])
        F.f(IRON, [t[i], t[j], e[j], e[i]])
    F.f(IRON, t[::-1])
    if not k.FAR:
        k.LAMPS.append([round(g[0], 2), round(y + h + 0.25, 2), round(g[1], 2), 0.0, 1.0])


# stretches of the raised pavement by the centre line's x: [from, to]; the gap is Nags Head Lane
DECK = {"deck1": (-1446.0, -1401.0), "deck2": (-1401.0, -1358.0), "deck3": (-1358.0, -1302.2), "deck4": (-1293.6, -1246.0), "deck5": (-1246.0, -1190.0), "deck6": (-1190.0, -1101.0)}
STAIR = sx(-1350.6)        # middle of the twin steps
FLIGHT = (sx(-1181.6), sx(-1175.2))       # the single flight: top, foot
OPEN = (-1227.4, -1219.0)                 # below the railway bridge: no wall, the paving runs down to the road
RAMP = 8.4                                # how far in from the centre line it is level again


def opening(x0, x1):
    return (sx(x0), sx(x1))


def far_edge(sa, sb):
    m = []
    for i in range(5):
        h = hit(sa + (sb - sa) * i / 4, 1, 6.0, 17.0, SOUTH)
        if h is not None:
            m.append(h)
    return (max(m) + 0.5) if m else None


def deck(name):
    x0, x1 = DECK[name]
    s0, s1 = sx(x0), sx(x1)
    o0, o1 = sx(OPEN[0]), sx(OPEN[1])
    ss = [s for s in stations(s0, s1, 4.0, [STAIR - 0.8, STAIR + 0.8, *FLIGHT]) if min(abs(s - o0), abs(s - o1)) > 0.3]
    if s0 < o0 < s1:
        ss = sorted(ss + [o0, o1])
    fe = [far_edge(a, b) for a, b in zip(ss, ss[1:])]
    for i in range(len(fe)):
        if fe[i] is None:
            near = [fe[j] for j in range(max(0, i - 2), min(len(fe), i + 3)) if fe[j]]
            fe[i] = max(max(near) if near else 12.7, 12.7)
    wall = "sb_wall"
    for (a, b), e in zip(zip(ss, ss[1:]), fe):
        x = st((a + b) / 2)[0]
        ua, ub, la, lb = up(a), up(b), lo(a), lo(b)
        if o0 - 0.01 < a and b < o1 + 0.01:
            strip("sb_herring", a, b, RAMP, max(e, RAMP + 0.5), ua, ub)
            A, B, C, D = P(a, 3.1), P(b, 3.1), P(b, RAMP), P(a, RAMP)
            ha, hb = la + 0.04, lb + 0.04
            gf(ground("sb_herring", (a + b) / 2), (*D, ua), (*C, ub), (*B, hb), (*A, ha))
            col((*A, ha), (*B, hb), (*C, ub), (*D, ua))
            for s, end in ((a, abs(a - o0) < 0.01), (b, abs(b - o1) < 0.01)):      # the wall's returns either side
                if end:
                    hs, hu = lo(s), up(s)
                    q = [(*P(s, W), hs - 1.0), (*P(s, RAMP), hs - 1.0), (*P(s, RAMP), hu + 0.02), (*P(s, W), hu + 0.06)]
                    gf(wall, *q)
                    gf(wall, *q[::-1])
                    r = P(s, 5.35)
                    pr = Frame((r[0] - 0.22, r[1]), (r[0] + 0.22, r[1]), (r[0], r[1] + 1), hu)
                    pr.box("sb_wall", 0, 0.44, -1.6, 0.35, 0.22, 0.22, "FKLR", always=True)
                    pr.box("sb_cope", -0.05, 0.49, 0.35, 0.45, 0.27, 0.27, "FKLRT", always=True)
            continue
        strip("sb_herring", a, b, 5.95, e, ua, ub)
        strip("sb_sett", a, b, 5.5, 5.95, ua - 0.015, ub - 0.015)
        if x < -1172.0:
            strip("sb_tar", a, b, 3.2, W, la + 0.1, lb + 0.1, 0.5)
        # the wall, its stone coping and what is behind the coping
        p, q, p1, q1 = P(a, W), P(b, W), P(a, 5.5), P(b, 5.5)
        ca, cb = ua + 0.06, ub + 0.06
        gf(wall, (*p, la - 2.2), (*p, ua - 0.12), (*q, ub - 0.12), (*q, lb - 2.2))
        col((*p, la - 1.2), (*q, lb - 1.2), (*q, cb), (*p, ca))
        o, r = P(a, W - 0.07), P(b, W - 0.07)
        gf("sb_cope", (*o, ua - 0.12), (*o, ca), (*r, cb), (*r, ub - 0.12))
        gf("sb_cope", (*p1, ca), (*q1, cb), (*r, cb), (*o, ca))
        gf("sb_cope", (*q1, ub - 0.05), (*q1, cb), (*p1, ca), (*p1, ua - 0.05))
        col((*p, ca), (*q, cb), (*q1, cb), (*p1, ca))
        if not k.FAR and ua - la > 1.2:
            # a projecting course and the odd weed from the joints
            for zz in (0.62,):
                o2, r2 = P(a, W - 0.035), P(b, W - 0.035)
                gf("sb_wall_dk", (*o2, ua - zz - 0.08), (*o2, ua - zz), (*r2, ub - zz), (*r2, ub - zz - 0.08))
            F = Frame(p, q, P((a + b) / 2, 9), ua)
            for j in range(k.rng.randint(0, 3)):
                xx, zz = k.rng.uniform(0.2, F.W - 0.2), -k.rng.uniform(0.2, min(1.8, ua - la - 0.3))
                for m in range(4):
                    F.blob(k.rng.choice(["#4a5a30", "#3c4b2a", "#5b6636"]), xx + k.rng.uniform(-0.2, 0.2), -0.05, zz + k.rng.uniform(-0.18, 0.18), k.rng.uniform(0.05, 0.13))
    # railings
    breaks = [s0, s1]
    runs = [[s0 + 0.1, s1]]

    def cut(c0, c1):
        out = []
        for a, b in runs:
            if c1 <= a or c0 >= b:
                out.append([a, b])
                continue
            if c0 - a > 0.5:
                out.append([a, c0])
            if b - c1 > 0.5:
                out.append([c1, b])
        runs[:] = out
    cut(o0 - 0.25, o1 + 0.25)
    cut(STAIR - 4.6, STAIR + 4.6)
    cut(*FLIGHT)
    if name == "deck6":
        cut(sx(-1106.5), s1 + 1)
    if name == "deck1":
        cut(s0, sx(-1442.0))
    for a, b in runs:
        rails(a, b, 5.33)
    if name == "deck3":
        twin()
        # the end by Nags Head Lane turns in
        panel(P(s1, 5.33), P(s1, 7.2), up(s1) + 0.02, up(s1) + 0.02, last=True)
    if name == "deck4":
        panel(P(s0, 5.33), P(s0, 7.0), up(s0) + 0.02, up(s0) + 0.02, last=True)
        gate(sx(-1254.6))
        vault(sx(-1256.6) - 1.4, 1.9, 1.75, 2)
        vault(sx(-1249.6), 0.95, 1.5, 1)
    if name == "deck2":
        vault(sx(-1387.6), 2.1, 1.75, 2, True)
        vault(sx(-1392.8), 1.2, 1.2, 0)
    if s0 < o0 < s1:              # two short grey bollards on the ramp
        for t in (0.35, 0.68):
            g = P(o0 + (o1 - o0) * t, 7.2)
            F = Frame(g, (g[0] + 1, g[1]), (g[0], g[1] - 1), up(o0) - 0.15)
            F.cyl("#4b4e50", 0, 0, -0.1, 0.85, 0.11, 0.1, 10)
            F.cyl("#3f4244", 0, 0, 0.85, 0.97, 0.13, 0.05, 10)
    if name == "deck6":
        flight()
        pier(sx(-1106.4), 5.35, 1.35)
    for x, d in {"deck1": [(-1428, 6.4)], "deck2": [(-1394, 6.4), (-1366, 6.4)], "deck3": [(-1336, 6.4), (-1312, 6.4)], "deck4": [(-1284, 6.4), (-1262, 6.4)], "deck5": [(-1244, 6.4), (-1206, 6.4)],
                 "deck6": [(-1170, 6.4), (-1142, 6.4), (-1116, 6.4)]}[name]:
        s = sx(x)
        column(P(s, d), up(s), 5.6 if x == -1262 else 3.6)
    # iron covers in the paving
    if not k.FAR:
        for i in range(int((s1 - s0) / 9)):
            s = s0 + 4 + i * 9 + k.rng.uniform(-2, 2)
            g = P(s, k.rng.uniform(6.6, 8.6))
            w = k.rng.choice([0.22, 0.3])
            h = up(s) + 0.012 + abs(up(s + 0.4) - up(s))
            gf("#3a3a3b", *[(g[0] + w * math.cos(-t * math.pi / 4), g[1] - w * math.sin(t * math.pi / 4), h) for t in range(8)])


def pier(s, d, h=1.35, w=0.5):
    g = P(s, d)
    F = Frame(P(s - w / 2, d), P(s + w / 2, d), P(s, d + 2), up(s))
    F.box("sb_wall", 0, w, -1.5, h, w / 2, w / 2, "FKLR", always=True)
    F.box("sb_cope", -0.07, w + 0.07, h, h + 0.14, w / 2 + 0.07, w / 2 + 0.07, "FKLRTB", always=True)


def twin():
    """Two stone flights rising to one landing against the wall, plain railings."""
    for sg in (-1, 1):
        rise = up(STAIR) - lo(STAIR + sg * 4.2) - 0.05
        n = max(8, round(rise / 0.18))
        going = 3.5 / n
        hb, ht = lo(STAIR + sg * 4.2) + 0.05, up(STAIR)
        at = lambda i: STAIR + sg * (0.75 + going * (n - i))
        d0, d1 = 3.85, W
        for i in range(n):
            a, b = at(i), at(i + 1)
            h0, h1 = hb + (ht - hb) * i / n, hb + (ht - hb) * (i + 1) / n
            A, B, C, D = P(a, d0), P(b, d0), P(b, d1), P(a, d1)
            q = [(*A, h1), (*D, h1), (*C, h1), (*B, h1)]
            gf("sb_cope", *(q if sg < 0 else q[::-1]))
            r = [(*A, h0), (*D, h0), (*D, h1), (*A, h1)]
            gf("sb_cope", *(r if sg < 0 else r[::-1]))
            f = [(*A, lo(a) - 1), (*B, lo(a) - 1), (*B, h1), (*A, h1)]
            gf("sb_wall", *(f if sg > 0 else f[::-1]))
        a, b = at(0), at(n)
        A, B, C, D = P(a, d0), P(b, d0), P(b, d1), P(a, d1)
        col((*A, hb), (*B, ht), (*C, ht), (*D, hb))
        col((*A, hb - 1), (*B, hb - 1), (*B, ht + 1.0), (*A, hb + 1.0))
        m = 2
        for i in range(m):
            u, v = a + (b - a) * i / m, a + (b - a) * (i + 1) / m
            hu, hv = hb + (ht - hb) * i / m, hb + (ht - hb) * (i + 1) / m
            pr = [(P(u, d0 + 0.08), hu + 0.02), (P(v, d0 + 0.08), hv + 0.02)]
            if sg > 0:
                pr = pr[::-1]
            panel(pr[0][0], pr[1][0], pr[0][1], pr[1][1], False, False, True, 1.0)
        # brick piers with stone caps at the foot, and the plain railing along the top
        F = Frame(P(a - 0.25, d0 + 0.2), P(a + 0.25, d0 + 0.2), P(a, 9), hb)
        F.box("sb_wall", -0.02, 0.5, -1, 1.05, 0.25, 0.25, "FKLR", always=True)
        F.box("sb_cope", -0.09, 0.57, 1.05, 1.2, 0.32, 0.32, "FKLRTB", always=True)
        c0, c1 = sorted((STAIR + sg * 0.75, STAIR + sg * 4.6))
        rails(c0, c1, 5.33, False, False)
    a, b = STAIR - 0.76, STAIR + 0.76
    h = up(STAIR)
    A, B, C, D = P(a, 3.85), P(b, 3.85), P(b, 5.6), P(a, 5.6)
    gf("sb_cope", (*D, h + 0.065), (*C, h + 0.065), (*B, h + 0.065), (*A, h + 0.065))
    col((*A, h + 0.06), (*B, h + 0.06), (*C, h + 0.06), (*D, h + 0.06))
    gf("sb_wall", (*A, lo(a) - 1), (*A, h + 0.06), (*B, h + 0.06), (*B, lo(b) - 1))
    panel(P(a, 3.93), P(b, 3.93), h + 0.06, h + 0.06, False, False, True, 1.0)


def flight():
    """The single stone flight by Doust Way, rising west along the wall."""
    st1, sf = FLIGHT[0] + 1.3, FLIGHT[1]
    hb, ht = lo(sf) + 0.05, up(FLIGHT[0])
    n = 11
    d0, d1 = 3.9, W
    for i in range(n):
        a, b = sf + (st1 - sf) * i / n, sf + (st1 - sf) * (i + 1) / n
        h0, h1 = hb + (ht - hb) * i / n, hb + (ht - hb) * (i + 1) / n
        A, B, C, D = P(a, d0), P(b, d0), P(b, d1), P(a, d1)
        gf("sb_cope", (*A, h1), (*B, h1), (*C, h1), (*D, h1))
        gf("sb_cope", (*D, h0), (*A, h0), (*A, h1), (*D, h1))
        gf("sb_wall", (*A, h1), (*A, lo(a) - 1), (*B, lo(a) - 1), (*B, h1))
    A, B, C, D = P(sf, d0), P(st1, d0), P(st1, d1), P(sf, d1)
    col((*A, hb), (*B, ht), (*C, ht), (*D, hb))
    col((*A, hb - 1), (*B, hb - 1), (*B, ht + 1.0), (*A, hb + 1.0))
    E, G = P(FLIGHT[0], d0), P(FLIGHT[0], 5.6)
    H, C2 = P(st1, d0), P(st1, 5.6)
    gf("sb_cope", (*G, ht + 0.065), (*C2, ht + 0.065), (*H, ht + 0.065), (*E, ht + 0.065))
    col((*G, ht + 0.06), (*C2, ht + 0.06), (*H, ht + 0.06), (*E, ht + 0.06))
    gf("sb_wall", (*E, lo(st1) - 1), (*E, ht + 0.06), (*H, ht + 0.06), (*H, lo(st1) - 1))
    gf("sb_wall", (*G, lo(st1) - 1), (*G, ht + 0.06), (*E, ht + 0.06), (*E, lo(st1) - 1))
    m = 3
    for i in range(m):
        t0, t1 = i / m, (i + 1) / m
        a, b = sf + (st1 - sf) * t0, sf + (st1 - sf) * t1
        panel(P(b, d0 + 0.08), P(a, d0 + 0.08), hb + (ht - hb) * t1 + 0.02, hb + (ht - hb) * t0 + 0.02, False, False, True, 1.0)
    panel(P(FLIGHT[0], d0 + 0.08), P(st1, d0 + 0.08), ht + 0.06, ht + 0.06, False, False, True, 1.0)
    panel(P(FLIGHT[0], d0 + 0.08), P(FLIGHT[0], 5.33), ht + 0.06, ht + 0.06, False, False, True, 1.0)
    rails(st1, sf, 5.33) if sf > st1 else None


def gate(s):
    """The leaf in the railing opposite Bath Hard Lane: heavier posts, a latch plate and a bolt on the ordinary panel."""
    if k.FAR:
        return
    F = Frame(P(s - 0.55, 5.33), P(s + 0.55, 5.33), P(s, 9), up(s) + 0.06)
    for x in (0, 1.1):
        F.box(IRON, x - 0.05, x + 0.05, 0, 1.34, 0.06, 0.06, "FKLRT")
        F.cyl(GOLD, x, 0, 1.34, 1.44, 0.04, 0.08, 6, False)
        F.cyl(GOLD, x, 0, 1.44, 1.62, 0.08, 0.0, 6)
    F.box(IRON, 0.9, 1.1, 0.72, 0.9, 0.035, 0.035, "FKLRTB")
    F.box(IRON, 0.05, 1.05, 0.5, 0.55, 0.03, 0.03, "FKTB")
    F.box(IRON, 0.98, 1.02, 0.02, 0.4, 0.035, 0.035, "FKLR")


def vault(s, w, h, leaves, arch=False):
    """A timber door in the retaining wall."""
    F = Frame(P(s - w / 2, W), P(s + w / 2, W), P(s, 9), lo(s) + 0.05)
    o = Op(w / 2, w, 0.0, h, "seg" if arch else "", 0.4 if arch else 0)
    c = "#4a3b2e" if leaves else "#3d2f29"
    F.rect(c, 0, w, 0, o.z1 + o.rise * 0.6, -0.03)
    if k.FAR:
        return
    n = max(3, int(w / 0.17))
    for i in range(1, n):
        F.rect("#2c231b", w * i / n - 0.008, w * i / n + 0.008, 0.02, h, -0.036)
    if leaves == 2:
        F.rect("#14100c", w / 2 - 0.015, w / 2 + 0.015, 0.02, h, -0.038)
    for x in (-0.12, w):
        F.box("sb_wall_dk", x, x + 0.12, 0, h, 0.06, 0, "FLR")
    if arch:
        F.arch_band("#7a4a36", o, 0.24, 0.05, foot=False)
    else:
        F.box("sb_cope", -0.15, w + 0.15, h, h + 0.18, 0.07, 0, "FLRTB")


def north_strip(s0, s1, kerb=True, mat="sb_flag"):
    """The pavement on the river side, from the kerb to the fronts."""
    ss = stations(s0, s1, 4.0)
    for a, b in zip(ss, ss[1:]):
        m = [h for h in (hit(a + (b - a) * i / 4, -1, 3.6, 15.0, NORTH) for i in range(5)) if h]
        e = min(max(m) + 0.4, 13.5) if m else 6.6
        ha, hb = (lo(a) + 0.12, lo(b) + 0.12) if kerb else (lo(a) + 0.045, lo(b) + 0.045)
        strip(mat, a, b, -e, -3.42, ha, hb, 0.8 if mat == "sb_sett" else 0.5)
        if not kerb:
            strip("sb_kerb", a, b, -3.5, -3.05, ha + 0.01, hb + 0.01)        # dropped kerb and channel stones
            continue
        strip("sb_kerb", a, b, -3.42, -3.27, ha + 0.005, hb + 0.005)
        p, q = P(a, -3.27), P(b, -3.27)
        gf("sb_cope", (*p, ha - 0.3), (*q, hb - 0.3), (*q, hb + 0.005), (*p, ha + 0.005))
        col((*p, ha - 0.3), (*q, hb - 0.3), (*q, hb), (*p, ha))


# ------------------------------------------------------------------ building kit on top of the frames
HEAD = "#a8583c"
WHITE = "#e9e8e2"


def mid(ring):
    return (sum(p[0] for p in ring) / len(ring), sum(p[1] for p in ring) / len(ring))


class Bld:
    """One building: its outline, the street front (points a to b of the outline) and the height of its doorstep."""

    def __init__(s, i, a, b, y0=None, side=None, ring=None, name=None):
        s.ring = ring or OUT[i]
        s.name = name or str(i)
        n = len(s.ring)
        k.REAR = None
        p, q = s.ring[a % n], s.ring[b % n]
        m = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2)
        ss, d = near_s(m)
        s.y = y0 if y0 is not None else (up(ss) if (side or ("south" if d > 0 else "north")) == "south" else lo(ss) + 0.12)
        s.inside = mid(s.ring)
        s.F = Frame(p, q, s.inside, s.y)
        s.W = s.F.W
        s.skip = [(p, q)]
        s.t0 = k.tris()
        s.D = max(s.F.loc(g)[1] for g in s.ring)

    def frame(s, a, b):
        n = len(s.ring)
        p, q = s.ring[a % n], s.ring[b % n]
        s.skip.append((p, q))
        return Frame(p, q, s.inside, s.y)

    def way(s, x0, x1, zt, p, q, side, ceil, y=0.0, floor=None):
        """A way right through at street level, x0..x1 of the front and zt high, out through the rear wall from outline point p to q:
        its sides and ceiling, and paving at the lane's heights (front, back) where the lane is narrower. body() then builds the rear wall and the collision round it. The lane is the map's own."""
        G = Frame(p, q, gp(s.F, (x0 + x1) / 2, 1.0), s.y)
        e = []
        for x in (x0, x1):          # where each side comes out: along the rear wall, and how deep
            a, b = G.loc(gp(s.F, x, 0)), G.loc(gp(s.F, x, 10))
            t = a[1] / (a[1] - b[1])
            e.append((a[0] + (b[0] - a[0]) * t, 10 * t))
        s.through = (x0, x1, zt, G, e)
        if k.FAR:
            return
        (_, d0), (_, d1) = e
        s.F.f(side, [(x0, y, -0.8), (x0, d0, -0.8), (x0, d0, zt), (x0, y, zt)])
        s.F.f(side, [(x1, d1, -0.8), (x1, y, -0.8), (x1, y, zt), (x1, d1, zt)])
        s.F.f(ceil, [(x0, d0, zt), (x1, d1, zt), (x1, y, zt), (x0, y, zt)])
        if floor:
            s.F.f("sb_tar", [(x0, y - 0.55, floor[0]), (x1, y - 0.55, floor[0]), (x1, d1, floor[1]), (x0, d0, floor[1])])

    def _round_way(s, mat, top, base):
        """The rear wall over the way, with plain back windows, and the building's collision with the way left open."""
        x0, x1, zt, G, e = s.through
        g0, g1 = sorted((e[0][0], e[1][0]))
        G.wall(mat, 0, G.W, -base, top, [Op((g0 + g1) / 2, g1 - g0, -0.8, zt + 0.8)], t=0.2)
        z = zt + 1.1
        while z + 1.6 < top and not k.FAR:
            for c in (G.W * 0.27, G.W * 0.73):
                G.rect("#dcdad0", c - 0.6, c + 0.6, z - 0.1, z + 1.6, -0.03)
                G.rect(("rc_glass", "#000000"), c - 0.47, c + 0.47, z + 0.06, z + 1.46, -0.05)
            z += 2.9
        A = lambda F, x, y=0.0: gp(F, x, y)
        lo_, hi, over = s.y - base, s.y + top, s.y + zt
        up = lambda a, b, z0, z1: col((*a, z0), (*b, z0), (*b, z1), (*a, z1))
        open_ = {frozenset((tuple(a), tuple(b))) for a, b in s.skip}
        n = len(s.ring)
        for i in range(n):
            a, b = s.ring[i], s.ring[(i + 1) % n]
            if frozenset((tuple(a), tuple(b))) not in open_:
                up(a, b, lo_, hi)
        for F, W, a, b in ((s.F, s.W, x0, x1), (G, G.W, g0, g1)):
            up(A(F, 0), A(F, a), lo_, hi)
            up(A(F, b), A(F, W), lo_, hi)
            up(A(F, a), A(F, b), over, hi)
        P0, P1, Q0, Q1 = A(s.F, x0), A(s.F, x1), A(s.F, x0, e[0][1]), A(s.F, x1, e[1][1])
        up(P0, Q0, lo_, over)
        up(P1, Q1, lo_, over)
        col((*P0, over), (*P1, over), (*Q1, over), (*Q0, over))

    def body(s, mat, top, cap="sb_flat", drop=0.0, base=3.0, skip=True):
        """The other walls, a flat cap `drop` below their top, and the collision."""
        k.body(mat, s.ring, s.y - base, s.y + top, s.skip if skip else ())
        r = k._ccw([tuple(p) for p in s.ring])
        k.face(cap, [k.wpt(*p, s.y + top - drop) for p in r])
        if getattr(s, "through", None):
            s._round_way(mat, top, base)
        else:
            solid(s.ring, s.y - base, s.y + top)

    def quad(s, x0=0.0, x1=None, y0=0.0, y1=None):
        x1 = s.W if x1 is None else x1
        y1 = s.D if y1 is None else y1
        g = lambda x, y: (s.F.game(x, y, 0)[0], s.F.game(x, y, 0)[2])
        return [g(x0, y0), g(x1, y0), g(x1, y1), g(x0, y1)]

    def roof(s, mat, wall, z, rise, kind="x", over=0.25, **q):
        k.roof(mat, wall or (mat if kind == "x" else None), s.quad(**q), s.y + z, rise, kind, over)

    def done(s):
        k.COUNT.append([s.name, k.tris() - s.t0])


def door(F, o, col, case=WHITE, style="ped", light=0.45, glazed=0.0, y=0.14, steps=0):
    """A panelled door in opening o with a classical case: "ped" pediment, "flat" cornice, "hood", "" none."""
    F.door(o, col, y, glazed=glazed, light=light)
    F.box("sb_cope", o.x0 - 0.15, o.x1 + 0.15, -0.3, max(0.03, o.z0), 0.32, 0.14, "FLRT")
    if steps:
        for i in range(steps):
            h = o.z0 * (steps - i) / (steps + 1)
            F.box("sb_cope", o.x0 - 0.2, o.x1 + 0.2, -0.5, h, 0.32 + 0.29 * (i + 1), -0.3 - 0.29 * i, "FLRT")
        for x in (o.x0 - 0.15, o.x1 + 0.15):
            F.beam(IRON, (x, -0.3, o.z0 + 0.95), (x, -0.35 - 0.29 * steps, 0.95), 0.035)
            F.beam(IRON, (x, -0.35 - 0.29 * steps, 0.0), (x, -0.35 - 0.29 * steps, 0.95), 0.035)
            F.beam(IRON, (x, -0.3, o.z0), (x, -0.3, o.z0 + 0.95), 0.03)
    if style:
        w, z = 0.2, o.top
        for a in (o.x0 - w, o.x1):
            F.box(case, a, a + w, 0, z + 0.05, 0.12, 0, "FLR", always=True)
            F.box(case, a - 0.03, a + w + 0.03, z - 0.08, z + 0.05, 0.17, 0)
        F.box(case, o.x0 - w, o.x1 + w, z + 0.05, z + 0.33, 0.13, 0, "FLRT", always=True)
        F.box(case, o.x0 - w - 0.12, o.x1 + w + 0.12, z + 0.33, z + 0.43, 0.32, 0)
        if style == "ped" and not k.FAR:
            a, b, c, r = o.x0 - w - 0.12, o.x1 + w + 0.12, z + 0.43, 0.4
            F.f(case, [(a, -0.26, c), (b, -0.26, c), ((a + b) / 2, -0.26, c + r)])
            F.f(case, [(a, -0.3, c), ((a + b) / 2, -0.3, c + r + 0.02), ((a + b) / 2, 0, c + r + 0.02), (a, 0, c)][::-1])
            F.f(case, [((a + b) / 2, -0.3, c + r + 0.02), (b, -0.3, c), (b, 0, c), ((a + b) / 2, 0, c + r + 0.02)][::-1])


def head(F, o, mat=HEAD, h=0.27, splay=0.09, out=0.012):
    """A flat brick arch over a window."""
    if k.FAR:
        return
    F.f(mat, [(o.x0 - 0.03, -out, o.z1), (o.x1 + 0.03, -out, o.z1), (o.x1 + 0.03 + splay, -out, o.z1 + h), (o.x0 - 0.03 - splay, -out, o.z1 + h)])


def fronts(F, mat, floors, heads=HEAD, sash=WHITE, sill="#d9d6cc", x0=0.0, x1=None, base=2.0, nx=1, nz=3):
    """Storeys from the ground up. floors: [height, [items]]; an item is ("s", centre, width, height, sill height[, dict]),
    ("d", centre, width, height, colour[, dict]) or ("o", Op); centres are fractions of the frontage. Returns the top."""
    x1 = F.W if x1 is None else x1
    z, L = 0.0, x1 - x0
    for n, (h, items) in enumerate(floors):
        ops, todo = [], []
        for it in items:
            o = it[-1] if isinstance(it[-1], dict) else {}
            if it[0] == "s":
                op = Op(x0 + it[1] * L, it[2], z + it[4], it[3], o.get("arch", ""), o.get("rise", 0))
                todo.append(("s", op, o))
            elif it[0] == "d":
                op = Op(x0 + it[1] * L, it[2], z + o.get("up", 0.02), it[3], o.get("arch", ""), o.get("rise", 0))
                todo.append(("d", op, dict(o, col=it[4])))
            else:
                op = it[1]
            ops.append(op)
        F.wall(mat, x0, x1, z - (base if n == 0 else 0), z + h, ops)
        for kind, op, o in todo:
            if kind == "s":
                F.sash(op, o.get("sash", sash), o.get("nx", nx), o.get("nz", nz), o.get("sill", sill))
                hd = o.get("head", heads)
                if hd:
                    if op.arch:
                        F.arch_band(hd, op, 0.22, 0.012, foot=False)
                    else:
                        head(F, op, hd, o.get("hh", 0.27), o.get("splay", 0.09), o.get("hout", 0.012))
            else:
                door(F, op, o["col"], o.get("case", WHITE), o.get("style", "ped"), o.get("light", 0.4), o.get("glazed", 0.0), steps=o.get("steps", 0))
        z += h
    return z


def parapet(F, mat, z, h, cope="sb_cope", band=None, x0=0.0, x1=None):
    x1 = F.W if x1 is None else x1
    F.rect(mat, x0, x1, z, z + h)
    F.box(cope, x0, x1, z + h, z + h + 0.08, 0.06, 0.32, "FKLRT", always=True)
    F.f(mat, [(x1, 0.28, z - 0.2), (x0, 0.28, z - 0.2), (x0, 0.28, z + h), (x1, 0.28, z + h)])
    if band:
        F.box(band, x0, x1, z - 0.14, z, 0.05, 0, "FT")
    return z + h


def gp(F, x, y):
    g = F.game(x, y, 0)
    return (g[0], g[2])


def bay(F, cx, w, z0, z1, out, col, sill=0.7, top=0.35, base=None, lights=1, flat=True, nz=3, splay=0.65, sash=None, roof="#6b6f73", nx=1, bow=0, headband=0.3):
    """A canted (or, with `bow` facets, curved) bay window from z0 to z1 above the doorstep."""
    if bow:
        pts = []
        for i in range(bow + 1):
            t = math.pi * i / bow
            pts.append((cx - w / 2 * math.cos(t), -out * math.sin(t) ** 0.7 if 0 < i < bow else 0.0))
    else:
        c = out * splay
        pts = [(cx - w / 2, 0.0), (cx - w / 2 + c, -out), (cx + w / 2 - c, -out), (cx + w / 2, 0.0)]
    for j, (a, b) in enumerate(zip(pts, pts[1:])):
        f = Frame(gp(F, *a), gp(F, *b), gp(F, cx, 3.0), F.y0)
        n = lights if (not bow and j == 1) else 1
        ops = []
        for m in range(n):
            pw = f.W / n
            ops.append(Op(pw * (m + 0.5), max(0.2, pw - (0.2 if pw > 0.7 else 0.12)), z0 + sill, z1 - z0 - sill - headband))
        zb = z0
        if base:
            f.rect(base, 0, f.W, z0 - (0.6 if z0 < 0.1 else 0), z0 + sill - 0.06)
            zb = z0 + sill - 0.06
        f.wall(col, 0, f.W, zb, z1, ops, t=0.08)
        for o in ops:
            f.sash(o, sash or col, nx, nz, None, t=0.08)
        f.box(col, -0.03, f.W + 0.03, z1 - 0.12, z1 + 0.06, 0.1, 0, "FTB", always=True)
        f.box(col, -0.02, f.W + 0.02, z0 + sill - 0.08, z0 + sill, 0.05, 0, "FT")
    F.f(roof, [(x, y - (0.08 if y else 0), z1 + 0.07) for x, y in pts])
    if z0 > 1.0:
        F.f(col, [(x, y, z0) for x, y in pts[::-1]])


def shop(F, x0, x1, top, z1, mat, col, fascia, parts, text="", ink="#e8d9a8", **kw):
    """A shopfront across x0..x1 with plain wall above it up to z1."""
    F.shopfront(x0, x1, top, col, fascia, parts, text, ink, **kw)
    if z1 > top:
        F.rect(mat, x0, x1, top - 0.02, z1)


def grid(F, mat, z0, floors, h, n, w=1.2, wh=1.5, sill=0.9, frame="#4a4e53", heads=None, x0=0.0, x1=None, bars=1, simple=False):
    """A modern front: equal windows in n bays over so many floors."""
    x1 = F.W if x1 is None else x1
    L = x1 - x0
    ops = []
    for f in range(floors):
        row = [Op(x0 + (i + 0.5) / n * L, w, z0 + f * h + sill, wh) for i in range(n)]
        if simple and not k.FAR:       # modern flats a street away: frame and glass as plates
            F.rect(mat, x0, x1, z0 + f * h, z0 + (f + 1) * h)
            for o in row:
                F.rect(frame, o.x0, o.x1, o.z0, o.z1, -0.015)
                g = "#ffb060" if k.rng.random() < 0.35 else "#000000"
                F.rect("#cfcdc4", o.x0 + 0.05, o.x1 - 0.05, o.z0 + 0.05, o.z1 - 0.05, -0.02)
                for a, b in ((o.x0 + 0.07, o.cx - 0.03), (o.cx + 0.03, o.x1 - 0.07)):
                    F.rect(("rc_glass", g), a, b, o.z0 + 0.07, o.z1 - 0.07, -0.025)
                F.box("#c9c6bc", o.x0 - 0.06, o.x1 + 0.06, o.z0 - 0.08, o.z0, 0.06, 0, "FT")
            continue
        F.wall(mat, x0, x1, z0 + f * h, z0 + (f + 1) * h, row, t=0.1)
        for o in row:
            if k.FAR:
                continue
            F.rect(("rc_glass", "#ffb060" if k.rng.random() < 0.35 else "#000000"), o.x0, o.x1, o.z0, o.z1, 0.1)
            F.frame(o, frame, 0.1, 0.06, 0.04)
            F.bars(o, frame, 0.1, bars, 0, 0.05)
            if heads:
                F.box(heads, o.x0 - 0.08, o.x1 + 0.08, o.z1, o.z1 + 0.16, 0.015, 0, "F")
    return z0 + floors * h


def allround(ring, mat, y0, floors, h, every=3.6, w=1.4, wh=1.5, frame="#4a4e53", base=None, base_h=0.0, roof="sb_flat", para=0.5, skip=(), balc=None, band=None):
    """A block of modern flats with windows on every long side."""
    r = [tuple(p) for p in ring]
    c = mid(r)
    top = base_h + floors * h
    for i in range(len(r)):
        p, q = r[i], r[(i + 1) % len(r)]
        # the side the wall faces: outwards from the ring's winding
        ccw = k._ccw(r) == r
        a, b = (p, q) if ccw else (q, p)
        nx, nz = (b[1] - a[1]), -(b[0] - a[0])
        L = math.hypot(nx, nz)
        ins = (a[0] - (-nx) / L * -1, a[1])
        # inwards = left of a to b in the kit's axes
        ex, ey = b[0] - a[0], -(b[1] - a[1])
        ins = (a[0] - ey / L * 2 + ex / 2, a[1] - ex / L * 2 - ey / 2)
        F = Frame(a, b, ins, y0)
        if base:
            F.rect(base, 0, F.W, -2.0, base_h)
            if F.W > 4 and not k.FAR:
                for j in range(max(1, int(F.W / 4))):
                    x = (j + 0.5) * F.W / max(1, int(F.W / 4))
                    F.rect(("rc_glass", "#ffb060" if j % 2 else "#000000"), x - 1.1, x + 1.1, 0.5, base_h - 0.5, -0.02)
        n = int(F.W / every)
        if n < 1:
            F.rect(mat, 0, F.W, base_h if base else -2.0, top)
        else:
            if not base:
                F.rect(mat, 0, F.W, -2.0, 0)
            grid(F, mat, base_h, floors, h, n, w, wh, 0.85, frame, simple=True)
            if band:
                for f in range(floors):
                    F.box(band, 0, F.W, base_h + f * h + h - 0.37, base_h + f * h + h - 0.17, 0.03, 0, "F", always=True)
            if balc and F.W > 14:
                for f in range(1 if not base else 0, floors):
                    for x in (1.8, F.W - 1.8):
                        balcony(F, x, base_h + f * h, 2.6, balc)
        F.box("sb_kerb", -0.1, F.W + 0.1, top, top + para, 0.1, 0.25, "FKLRT", always=True)
    k.face(roof, [k.wpt(*p, y0 + top + 0.1) for p in k._ccw(r)])
    solid(r, y0 - 2.0, y0 + top)


def balcony(F, x, z, w, col="#2a2c2f", out=1.1):
    F.box("#8c8d8c", x - w / 2, x + w / 2, z - 0.12, z, out, 0, "FLRTB", always=True)
    F.railing(x - w / 2 + 0.03, x + w / 2 - 0.03, z, 1.05, out - 0.05, col, 0.5, floor=False)
    if not k.FAR:
        F.rect(("rc_glass", "#000000"), x - 0.8, x + 0.8, z + 0.05, z + 2.1, -0.02)
        F.box("#4a4e53", x - 0.03, x + 0.03, z + 0.05, z + 2.1, 0.03, 0, "FLR")


def wall_lamp(F, x, z):
    F.lantern(x, z, 0.75, 1.0)

def pediment(F, a, b, z, r, out, case):
    """A solid triangular pediment from a to b, its foot at z."""
    m = (a + b) / 2
    F.f(case, [(a, -out + 0.04, z), (b, -out + 0.04, z), (m, -out + 0.04, z + r)])
    for sg in (0, 1):
        q = [(a, -out, z), (m, -out, z + r), (m, 0, z + r), (a, 0, z)] if sg == 0 else [(m, -out, z + r), (b, -out, z), (b, 0, z), (m, 0, z + r)]
        F.f(case, q[::-1])
        c, d = q[0], q[1]
        F.f(case, [(c[0], -out, c[2] - 0.1), (d[0], -out, d[2] - 0.1), (d[0], -out, d[2] + 0.02), (c[0], -out, c[2] + 0.02)])
        F.f(case, [(c[0], -out, c[2] - 0.1), (c[0], 0, c[2] - 0.1), (d[0], 0, d[2] - 0.1), (d[0], -out, d[2] - 0.1)])


def arch_case(F, o, col, case, out=0.4, r=0.6, w=0.42):
    """A panelled door under a fanlight in a round arch, set in a pilastered case with a solid pediment."""
    a, b, t = o.x0 - w, o.x1 + w, o.top + 0.14
    F.wall(case, a, b, o.z0, t, [o], y=-0.08, t=0.24)
    F.door(o, col, 0.14)
    F.arch_band(case, o, 0.13, 0.13, foot=False)
    for x in (a, b - 0.24):
        F.box(case, x, x + 0.24, o.z0, t, 0.17, 0, "FLR")
        F.box(case, x - 0.04, x + 0.28, t - 0.16, t, 0.23, 0)
        F.box(case, x, x + 0.24, t + 0.05, t + 0.32, out - 0.08, 0)
    F.box(case, a, b, t, t + 0.3, 0.2, 0, "FLRT", always=True)
    F.box(case, a - 0.16, b + 0.16, t + 0.3, t + 0.42, out, 0, always=True)
    if not k.FAR:
        pediment(F, a - 0.16, b + 0.16, t + 0.42, r, out, case)


def recess(F, o, deep=4.0, mat="sb_dark", back="#101112", ceil="#2a2622", floor="sb_tar", y=0.0):
    """A deep passage behind a square opening: sides, ceiling, floor and a dark far end."""
    if k.FAR:
        return
    a, b, z0, z1 = o.x0, o.x1, o.z0, o.z1
    F.f(mat, [(a, y, z0 - 0.4), (a, deep, z0 - 0.4), (a, deep, z1), (a, y, z1)])
    F.f(mat, [(b, deep, z0 - 0.4), (b, y, z0 - 0.4), (b, y, z1), (b, deep, z1)])
    F.f(ceil, [(a, deep, z1), (b, deep, z1), (b, y, z1), (a, y, z1)])
    F.f(floor, [(a, y - 0.1, z0 + 0.02), (b, y - 0.1, z0 + 0.02), (b, deep, z0 + 0.02), (a, deep, z0 + 0.02)])
    F.rect(back, a, b, z0 - 0.4, z1, deep)


# ------------------------------------------------------------------ the terraces on St Margaret's Banks, west to east

def terrace(i, a, b, mat, hs=(3.05, 2.9, 2.5), dx=0.27, dcol="#26324a", win=(0.27, 0.76), gx=0.76, para=0.95, w=1.05, heads=HEAD, side=None,
            pots=0.9, style="ped", dh=2.35, upper=None, body=True, stack="sb_brown", ring=None, up_=0.02, steps=0, fluted=False):
    """The Banks house: three storeys, two bays, white doorcase and orange-red heads."""
    B = Bld(i, a, b, ring=ring)
    F = B.F
    it = [("d", dx, 1.0, dh, dcol, {"style": style, "up": up_, "steps": steps})] if dx is not None else []
    it += [("s", x, w, 1.75, 0.75 + (up_ if steps else 0)) for x in (gx if isinstance(gx, (tuple, list)) else [gx])]
    fl = [(hs[0], it), (hs[1], [("s", x, w, 1.75, 0.6) for x in win]), (hs[2], [("s", x, w, 1.35, 0.6) for x in win])]
    if upper:
        fl[2] = (hs[2], upper)
    z = fronts(F, mat, fl, heads)
    if fluted and not k.FAR:
        for sg in (-1, 1):
            for j in (-1, 1):
                xx = B.W * dx + sg * 0.6 + j * 0.05
                F.rect("#b9b8b2", xx - 0.012, xx + 0.012, up_ + 0.15, up_ + dh - 0.1, -0.125)
    t = parapet(F, mat, z, para)
    B.body(side or mat, t, drop=0.7)
    if pots is not None:
        F.chimney(stack, B.W * pots, B.D * 0.45, t - 0.9, t + 1.5, 0.7, 1.7, 4)
    return B, F, z, t


def g_west_banks():
    # flats behind the car park: 180 and 181 share one front, Victorian, over a wide shop
    r = [(-1452.7, 534.1), (-1457.8, 530.7), (-1463, 538.3), (-1469.1, 547.2), (-1464.1, 550.6), (-1459.6, 544.1), (-1456.7, 546.1), (-1453.7, 541.7), (-1452.7, 542.4), (-1448.8, 536.7)]
    B = Bld(180, 9, 1, y0=5.25, ring=r)
    B.skip = [(r[9], r[0]), (r[0], r[1])]
    F, W = B.F, B.W
    k.body("sb_yellow", r, 2.5, 5.25 + 11.0, B.skip, {(r[1], r[2]): "sb_white", (r[2], r[3]): "sb_white"})
    k.face("sb_flat", [k.wpt(*p, 5.25 + 10.4) for p in k._ccw(r)])
    solid(r, 2.5, 16.2)
    m = W * 0.42
    for x0, x1, pr, fc, tx in ((0.35, m, [("w", 3.0), ("d", 0.9)], "#33424f", ""), (m + 0.35, W - 0.35, [("w", 3.6), ("d", 1.0)], "#d9ceb0", "FURNISHERS")):
        shop(F, x0, x1, 3.7, 3.9, "sb_dark", "#33424f", fc, pr, tx, "#2f3a44", riser=0.7, cornice="sb_stone", goods=["#8d8578", "#c9c2b2", "#6d6a62"], lights=0, mull=0)
        if not k.FAR:           # small round heads across the glass
            ww = (x1 - x0 - 0.72) * pr[0][1] / (pr[0][1] + pr[1][1])
            n = 5 if x0 > 1 else 4
            for i in range(n):
                q = Op(x0 + 0.24 + ww * (i + 0.5) / n, ww / n - 0.06, 0.7, 1.55, "round")
                F.arch_band("#33424f", q, 0.06, -0.03, y=0.02)
    for x in (0.0, m, W - 0.35):
        F.box("sb_stone", x, x + 0.35, -0.4, 3.9, 0.2, 0, "FLR", always=True)
        F.box("sb_stone", x - 0.08, x + 0.43, 3.35, 3.9, 0.32, 0)
    z = 3.9
    for h, wh, xs in ((3.3, 1.9, (0.15, 0.3, 0.58, 0.72, 0.86)), (3.0, 1.7, (0.15, 0.3, 0.63, 0.79))):
        ops = [Op(W * x, 0.95, z + 0.75, wh, "seg", 0.16) for x in xs]
        F.wall("sb_dark", 0, W, z, z + h, ops)
        for o in ops:
            F.sash(o, WHITE, 0, 1, "#d8ccb0")
            F.arch_band("#cfc3a6", o, 0.2, 0.04, foot=False)
            F.box("#d8ccb0", o.cx - 0.1, o.cx + 0.1, o.top, o.top + 0.3, 0.08, 0, "FLR")
        F.box("sb_stone", 0, W, z + h - 0.22, z + h, 0.08, 0, "FTB", always=True)
        z += h
    F.cornice("sb_stone", 0, W, z, [(0.12, 0.15), (0.3, 0.16)])
    F.box("sb_stone", 0, W, z + 0.3, z + 1.05, 0.0, 0.25, "FKT", always=True)
    if not k.FAR:
        for i in range(int(W / 0.32)):
            F.rect("#8f8771", i * 0.32 + 0.1, i * 0.32 + 0.24, z + 0.42, z + 0.9, -0.01)
    F.f("sb_stone", [(W * 0.4, -0.1, z + 1.0), (W * 0.6, -0.1, z + 1.0), (W * 0.57, -0.1, z + 1.6), (W * 0.5, -0.1, z + 2.0), (W * 0.43, -0.1, z + 1.6)])
    F.f("sb_stone", [(W * 0.6, 0.1, z + 1.0), (W * 0.4, 0.1, z + 1.0), (W * 0.43, 0.1, z + 1.6), (W * 0.5, 0.1, z + 2.0), (W * 0.57, 0.1, z + 1.6)])
    F.chimney("sb_yellow", 0.6, 3.5, 10, 12.8, 0.8, 2.2, 5)
    F.chimney("sb_yellow", W - 0.6, 5.5, 10, 12.8, 0.8, 1.6, 4)
    B.done()
    # 182: white weatherboard house
    B = Bld(182, 0, 1)
    F, W = B.F, B.W
    D = {"head": None, "sill": "#3a3a3a"}
    z = fronts(F, "sb_board", [(2.9, [("d", 0.82, 0.95, 2.05, "#3f6a4c", {"style": "", "light": 0.0}), ("s", 0.16, 0.85, 1.3, 0.9, D)]), (2.8, [("s", 0.76, 0.85, 1.9, 0.4, D)]), (2.2, [("s", 0.2, 0.8, 0.95, 0.85, D), ("s", 0.5, 0.8, 0.95, 0.85, D), ("s", 0.8, 0.8, 0.95, 0.85, D)])], None)
    bay(F, W * 0.36, 2.9, 3.1, 5.75, 0.8, WHITE, 0.55, lights=2, roof="sb_slate")
    ops = [Op(W * 0.36 + d, 0.85, 0.9, 1.3) for d in (-0.5, 0.5)]
    for o in ops:
        F.rect(("rc_glass", "#ffb060"), o.x0, o.x1, o.z0, o.z1, -0.01)
        F.frame(o, WHITE, -0.01, 0.07, 0.03)
        F.bars(o, WHITE, -0.01, 1, 2)
    x, zz = W * 0.82, 2.3          # pointed porch hood on its brackets
    F.f("sb_slate", [(x - 1.0, -0.95, zz), (x, -0.95, zz + 0.62), (x, 0, zz + 0.62), (x - 1.0, 0, zz)][::-1])
    F.f("sb_slate", [(x, -0.95, zz + 0.62), (x + 1.0, -0.95, zz), (x + 1.0, 0, zz), (x, 0, zz + 0.62)][::-1])
    F.f(WHITE, [(x - 0.96, -0.94, zz), (x + 0.96, -0.94, zz), (x, -0.94, zz + 0.59)])
    for sg in (-0.85, 0.85):
        F.beam(WHITE, (x + sg, -0.9, zz), (x + sg, 0, zz - 0.8), 0.08)
    B.body("sb_board", z)
    B.roof("sb_slate", None, z, 1.7, "hip", 0.35, x0=-0.3, x1=W + 0.3, y0=-0.35, y1=11.0)
    F.box("#3a3a3a", -0.3, W + 0.3, z - 0.12, z + 0.02, 0.35, 0, "FLRTB", always=True)
    F.chimney("sb_brown", W - 0.9, 5, z, z + 2.9, 0.7, 1.1, 3)
    B.done()
    # its raised garden: brick walls with shrubs over them, the dark steps between, a gate pier at the right
    G = Frame(gp(F, 0, -3.6), gp(F, W, -3.6), B.inside, B.y)
    st0, st1 = W * 0.82 - 0.6, W * 0.82 + 0.6
    for x0, x1 in ((0.0, st0), (st1, W)):
        G.box("sb_red", x0, x1, -0.6, 0.95, 0.0, 0.25, "FKLR", always=True)
        G.box("sb_cope", x0 - 0.03, x1 + 0.03, 0.95, 1.03, 0.04, 0.3, "FKLRT", always=True)
        G.box("sb_hedge", x0 + 0.1, x1 - 0.1, 0.4, 1.0, -0.3, 1.9, "FKLRT", always=True)
        for j in range(int((x1 - x0) * 7)):
            G.blob(k.rng.choice(["#4e6b34", "#6f8f3c", "#a4462f", "#5d7a3b", "#7b8a40", "#41592c"]), k.rng.uniform(x0 + 0.15, x1 - 0.15), k.rng.uniform(0.35, 1.7), 1.05 + k.rng.uniform(0, 0.45), k.rng.uniform(0.18, 0.4))
        col((*gp(G, x0, 0), B.y - 0.5), (*gp(G, x1, 0), B.y - 0.5), (*gp(G, x1, 0), B.y + 1.1), (*gp(G, x0, 0), B.y + 1.1))
    for j in range(4):
        G.box("#2f3032", st0, st1, -0.4, 0.16 * (j + 1), 0.25 - 0.3 * j, -0.05 + 0.3 * j, "FT")
    G.box("#2f3032", st0, st1, -0.4, 0.64, -0.95, 3.6, "FT", always=True)
    for x in (st0 + 0.03, st1 - 0.03):
        G.beam(IRON, (x, -0.2, 0.95), (x, 0.95, 1.55), 0.035)
        G.beam(IRON, (x, -0.2, 0), (x, -0.2, 0.95), 0.03)
    G.box("sb_red", W - 0.1, W + 0.4, -0.6, 1.9, 0.12, 0.38, "FKLR", always=True)
    G.box("sb_cope", W - 0.16, W + 0.46, 1.9, 2.02, 0.18, 0.44, "FKLRTB", always=True)
    # 183: neo-Georgian flats, the carriage opening two storeys tall between cream pilasters, a broad gable over the middle
    B = Bld(183, 1, 2)
    F, W = B.F, B.W
    e = 4.9
    ga = Op(W / 2, 3.3, 0.0, 4.2)
    sd = [Op(W * x, 1.15, 0.75, 3.2) for x in (0.095, 0.235, 0.765, 0.905)]
    F.wall("sb_cream", 0, W, -0.6, e, [ga] + sd, t=0.3)
    recess(F, ga, 5.5, "sb_dark", y=0.3)
    for o in sd:
        F.sash(o, WHITE, 1, 4, "#d9d0ba", t=0.3)
        F.box(WHITE, o.x0, o.x1, 2.15, 2.6, -0.16, 0.3, "FTB")
    for x in (0.02, 0.165, 0.31, 0.69, 0.835, 0.98):
        F.box("sb_cream", W * x - 0.17, W * x + 0.17, -0.5, e - 0.5, 0.16, 0, "FLR", always=True)
        F.box("sb_cream", W * x - 0.24, W * x + 0.24, e - 0.72, e - 0.5, 0.22, 0)
    F.cornice("sb_cream", 0, W, e - 0.5, [(0.12, 0.32), (0.3, 0.2)])
    z = e + 0.02
    for h, wh, si, bal in ((2.85, 1.75, 0.45, True), (2.5, 1.45, 0.5, False)):
        ops = [Op(W * x, 1.05, z + si, wh) for x in (0.12, 0.385, 0.615, 0.88)]
        F.wall("sb_brown", 0, W, z, z + h, ops)
        for o in ops:
            F.sash(o, WHITE, 1, 3)
            head(F, o, "#a05a3e")
            if bal:
                F.railing(o.x0 - 0.15, o.x1 + 0.15, o.z0 - 0.05, 0.85, 0.3)
        z += h
    t = parapet(F, "sb_brown", z, 0.35, "#4a4644")
    g0, g1, rs = W * 0.25, W * 0.75, 1.75
    F.f("sb_brown", [(g0, -0.03, z), (g1, -0.03, z), (g1, -0.03, t), (W * 0.5, -0.03, t + rs), (g0, -0.03, t)])
    F.f("sb_brown", [(g1, 0.3, t), (g0, 0.3, t), (W * 0.5, 0.3, t + rs)])
    for p, q in (((g0 - 0.12, t - 0.02), (W / 2, t + rs + 0.05)), ((W / 2, t + rs + 0.05), (g1 + 0.12, t - 0.02))):
        F.f("#4a4644", [(p[0], -0.12, p[1]), (q[0], -0.12, q[1]), (q[0], -0.12, q[1] + 0.13), (p[0], -0.12, p[1] + 0.13)])
        F.f("#4a4644", [(p[0], -0.12, p[1] + 0.13), (q[0], -0.12, q[1] + 0.13), (q[0], 0.35, q[1] + 0.13), (p[0], 0.35, p[1] + 0.13)])
    F.disc("sb_stone", W / 2, t + 0.62, 0.42, 0.42, 0.1, 14, 0.07)
    F.disc("sb_brown", W / 2, t + 0.62, 0.28, 0.28, 0.115, 14, 0.02)
    F.cyl("sb_cope", W / 2, 0.1, t + rs + 0.1, t + rs + 0.55, 0.12, 0.03, 6)
    B.body("sb_brown", t, drop=0.6)
    k.roof("sb_slate", "sb_brown", [gp(F, g0, 0.3), gp(F, g1, 0.3), gp(F, g1, 7.5), gp(F, g0, 7.5)], B.y + t - 0.1, rs, "y", 0.0)
    B.done()


def g_west_banks2():
    # 179: long house set back behind its garden
    r = [(-1410.8, 579.6), (-1411.9, 579.3), (-1422.3, 576), (-1425.4, 585.2), (-1413.5, 589)]
    B = Bld(179, 1, 2, ring=r)
    F, W = B.F, B.W
    xs = [0.1, 0.3, 0.5, 0.7, 0.9]
    z = fronts(F, "sb_redbrown", [(3.2, [("d", 0.5, 1.1, 2.3, "#2f3a34", {"style": "flat"})]), (3.0, [("s", x, 1.05, 1.7, 0.7) for x in xs])], HEAD)
    for x in (0.2, 0.8):
        bay(F, W * x, 3.0, 0, 3.0, 0.8, WHITE, 0.7, lights=2)
    F.cornice(WHITE, 0, W, z, [(0.15, 0.12), (0.35, 0.16)])
    F.dentils(WHITE, 0, W, z - 0.14, 0.12)
    B.body("sb_redbrown", z + 0.25)
    B.roof("sb_tile", None, z + 0.28, 3.0, "mansard", 0.0, y1=9.4)
    for x in xs:
        F.dormer(W * x, 0.3, z + 0.7, 1.15, 1.25, WHITE, "#4a4c50", depth=1.2)
    for x in (0.8, W - 0.8):
        F.chimney("sb_red", x, 4.8, z + 1, z + 5.0, 0.8, 1.9, 5)
    B.done()
    # hedge and low wall before it
    F = Frame(gp(F, 0.3, -4.2), gp(F, W, -4.2), gp(F, W / 2, 3), B.y)
    F.box("sb_hedge", 0, F.W, 0, 1.2, 0.45, 0.45, "FKLRT", always=True)
    # shrubs behind the railing in front of 183
    for x0, x1 in ((-1424.5, -1420.6), (-1416.6, -1412.5)):
        s0, s1 = sx(x0), sx(x1)
        F = Frame(P(s0, 10.4), P(s1, 10.4), P((s0 + s1) / 2, 14), up((s0 + s1) / 2))
        F.box("sb_hedge", 0, F.W, -0.2, 0.8, 0.4, 0.4, "FKLRT", always=True)
        for j in range(18):
            F.blob(k.rng.choice(["#4e6b34", "#6f8f3c", "#5d7a3b", "#a4462f"]), k.rng.uniform(0.1, F.W - 0.1), k.rng.uniform(-0.3, 0.3), 0.85 + k.rng.uniform(-0.1, 0.3), k.rng.uniform(0.2, 0.4))
    # 184: the grand house over a cream half-basement
    B = Bld(184, 0, 1)
    F, W = B.F, B.W
    b0 = 1.35
    F.wall("sb_cream", 0, W, -0.6, b0, [Op(W * x, 1.0, 0.25, 0.8) for x in (0.1, 0.29, 0.75, 0.92)], t=0.2)
    if not k.FAR:
        for x in (0.1, 0.29, 0.75, 0.92):
            o = Op(W * x, 1.0, 0.25, 0.8)
            F.sash(o, "#e4dcc6", 2, 1, None, t=0.2)
    F.box("sb_stone", 0, W, b0, b0 + 0.14, 0.06, 0, "FT", always=True)
    f = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + b0 + 0.14)
    xs = (0.1, 0.29, 0.5, 0.71, 0.9)
    C = {"head": None, "sash": "#e8dfc6", "nx": 2, "sill": "#3b3633"}
    o = Op(W * 0.5, 1.15, 0.02, 2.15, "round")
    z = fronts(f, "sb_redbrown", [(3.6, [("s", x, 1.1, 2.1, 0.75, C) for x in (0.1, 0.27, 0.75, 0.91)] + [("o", o)]), (3.3, [("s", x, 1.1, 2.0, 0.65, C) for x in xs]), (2.5, [("s", x, 1.05, 1.15, 0.65, C) for x in xs])], None, base=0.0)
    if not k.FAR:
        for x in (0.1, 0.27, 0.75, 0.91):
            for a in (W * x - 0.72, W * x + 0.55):
                f.box("sb_stone", a, a + 0.17, 0.7, 3.0, 0.05, 0, "FLR")
            f.box("sb_stone", W * x - 0.72, W * x + 0.72, 2.85, 3.03, 0.06, 0, "FT")
    f.box("sb_stone", 0, W, 3.5, 3.75, 0.07, 0, "FTB", always=True)
    arch_case(f, o, "#26282b", "sb_stone", 0.5, 0.75)
    n = 7
    for i in range(n):
        F.box("sb_cope", W * 0.5 - 0.95, W * 0.5 + 0.95, -0.4, (b0 + 0.12) * (n - i) / n, 0.35 + 0.3 * (i + 1), -0.3 * i, "FLRT", always=i < 2)
    for x in (W * 0.5 - 0.9, W * 0.5 + 0.9):
        F.beam(IRON, (x, -0.4, b0 + 1.1), (x, -0.4 - 0.3 * n, 1.0), 0.04)
        F.beam(IRON, (x, -0.4 - 0.3 * n, 0), (x, -0.4 - 0.3 * n, 1.0), 0.04)
        for i in range(1, 6):
            F.beam(IRON, (x, -0.4 - 0.3 * n * i / 6, b0 * (1 - i / 6)), (x, -0.4 - 0.3 * n * i / 6, b0 * (1 - i / 6) + 1.05), 0.022)
    F.box("#d8b43a", W - 0.55, W - 0.5, 3.6, 4.6, 0.9, -0.1, "FLRTB")
    f.cornice(WHITE, 0, W, z, [(0.14, 0.12), (0.4, 0.18)])
    f.dentils(WHITE, 0, W, z - 0.16, 0.14)
    t = parapet(f, "sb_redbrown", z + 0.3, 0.7)
    B.body("sb_redbrown", t + b0 + 0.14, drop=0.7)
    for x in (1.0, W - 1.0):
        F.chimney("sb_redbrown", x, 6, 11, 14.2, 0.9, 2.2, 6)
    B.done()
    # 138: the little theatre: blank rendered walls, off-white over tan; the way in is up the gated alley at the right
    B = Bld(138, 15, 16)
    F, W = B.F, B.W
    e1, e2 = B.frame(16, 17), B.frame(17, 0)
    for E in (F, e1, e2):
        E.rect("sb_cream", 0, E.W, 2.4, 5.6)
        E.rect("sb_tan", 0, E.W, -1.0, 2.4)
        E.box("sb_kerb", 0, E.W, 5.6, 5.72, 0.08, 0.3, "FKLRT", always=True)
    for E, p in ((F, [(W * 0.3, 0.1), (W - 0.9, 0.1), (W - 0.85, 1.9), (W * 0.62, 2.0), (W * 0.3, 1.7)]), (e2, [(0.5, 0.2), (e2.W - 0.3, 0.1), (e2.W - 0.4, 1.5), (0.5, 1.75)])):
        E.f("sb_cream", [(x, -0.015, z) for x, z in p])
    F.cyl("#a9adae", W * 0.55, -0.06, -0.3, 5.5, 0.03, n=5, cap=False)
    e2.box("#e9ebe8", 0.5, e2.W - 0.3, 3.7, 5.0, 0.06, 0, always=True)
    e2.text("LITTLE", e2.W / 2 + 0.1, 4.65, 0.07, 0.28, "#3a4450", e2.W - 1.2)
    e2.text("THEATRE", e2.W / 2 + 0.1, 4.15, 0.07, 0.28, "#3a4450", e2.W - 1.2)
    for x in (0.15, 0.32):
        e2.cyl("#1d1e20", x, -0.08, -0.4, 4.4, 0.05, n=6, cap=False)
    A = B.frame(0, 1)       # narrow annexe by the yard
    z = fronts(A, "sb_tan", [(2.9, [("d", 0.22, 0.85, 2.05, "#2f2c2a", {"style": "", "light": 0.0}), ("s", 0.68, 1.4, 1.3, 0.8, {"head": None, "sash": "#d6d2c6", "nx": 4})]), (2.7, [("s", 0.5, 1.0, 1.6, 0.6, {"head": None, "nx": 2})])], None)
    # flank: off-white above, tan below
    e = B.frame(1, 2)
    e.rect("sb_tan", 0, e.W, -1, 2.4)
    e.rect("sb_cream", 0, e.W, 2.4, 5.6)
    # the alley between the theatre and the grand house: ramp, door at its head, tall black gate and rail
    a0, a1 = B.ring[14], B.ring[13]
    H = Frame(a0, a1, B.inside, B.y)
    B.skip.append((B.ring[14], B.ring[13]))
    od = Op(H.W * 0.45, 1.1, 0.5, 2.1)
    H.wall("sb_cream", 0, H.W, -1, 5.6, [od])
    door(H, od, "#22262b", style="", light=0.0)
    G = Frame(gp(F, W, 0), gp(F, W + 4.4, 0), B.inside, B.y)
    G.f("sb_flat", [(0, 0, 0.02), (4.2, 0, 0.02), (4.2, 3.2, 0.5), (0, 3.2, 0.5)])
    for i in range(12):
        G.beam(IRON, (0.12 + i * 0.13, 0.05, 0.1), (0.12 + i * 0.13, 0.05, 2.5), 0.03)
    for z0 in (0.1, 1.2, 2.5):
        G.beam(IRON, (0.05, 0.05, z0), (1.6, 0.05, z0), 0.045, always=True)
    for x in (0.05, 1.6):
        G.beam(IRON, (x, 0.05, -0.1), (x, 0.05, 2.7), 0.07, always=True)
    G.box("sb_brown", 1.75, 4.3, -0.5, 0.8, 0.1, 0.1, "FKLR", always=True)
    G.box("sb_cope", 1.7, 4.35, 0.8, 0.9, 0.15, 0.15, "FKLRT", always=True)
    G.flowers(2.0, 4.1, 1.0, -0.1)
    G.beam(IRON, (1.75, 0.2, 1.7), (4.2, 0.2, 1.1), 0.05)
    B.body("sb_cream", 5.6, "sb_flat")
    k.roof("sb_tile", "sb_cream", [(-1398.4, 580.6), (-1390.6, 584.5), (-1395, 609.1), (-1404.1, 607.0)], B.y + 5.6, 2.6, "y", 0.2)
    B.done()
    # 178: gable end to the yard
    B = Bld(178, 5, 6)
    F, W = B.F, B.W
    z = fronts(F, "sb_brown", [(3.0, [("s", 0.5, 1.0, 1.6, 0.8)]), (2.9, [("s", 0.5, 1.0, 1.5, 0.7)])])
    B.body("sb_brown", z)
    B.roof("sb_tile", "sb_brown", z, 2.6, "x", 0.2)
    e = Frame((-1384.6, 594.5), (-1382.7, 592.0), (-1381, 595), B.y)
    e.box("sb_redbrown", 0.0, 2.9, -0.6, 2.5, 1.6, 0, "FLR", always=True)
    e.rect("#8a9a80", 0.95, 1.9, 0.4, 2.35, -1.62)
    e.rect(WHITE, 0.85, 2.0, 0.4, 2.45, -1.61)
    e.f("sb_tile", [(-0.3, -1.95, 2.45), (3.2, -1.95, 2.45), (2.5, 0, 3.7), (0.3, 0, 3.7)])
    e.f("sb_tile", [(-0.3, 0, 2.45), (-0.3, -1.95, 2.45), (0.3, 0, 3.7)])
    e.f("sb_tile", [(3.2, -1.95, 2.45), (3.2, 0, 2.45), (2.5, 0, 3.7)])
    for i in range(3):
        e.box("sb_cope", 0.75, 2.1, -0.3, 0.4 - 0.13 * i, 1.9 + 0.28 * i, -1.6, "FLRT")
    B.done()


def g_mid_banks():
    # 177: mirrored pair with canted bays and round-arched doors side by side
    B = Bld(177, 4, 5)
    F, W = B.F, B.W
    dr = {"arch": "round", "style": "", "light": 0.0}
    U = [("s", x, 1.0, 1.65, 0.65) for x in (0.12, 0.35, 0.65, 0.88)]
    z = fronts(F, "sb_brown", [(3.1, [("d", 0.435, 0.95, 2.05, "#2d3b52", dr), ("d", 0.565, 0.95, 2.05, "#7b2f2a", dr)]), (2.9, U)])
    for x in (0.435, 0.565):
        F.arch_band("#a8583c", Op(W * x, 0.95, 0.02, 2.05, "round"), 0.23, 0.02, foot=False)
        F.box("#9a4a34" if x < 0.5 else "#2b2b2c", W * x - 0.5, W * x + 0.5, -0.3, 0.12, 0.5, 0, "FLRT")
    for x in (0.18, 0.82):
        bay(F, W * x, 2.9, 0, 2.95, 0.75, WHITE, 0.8, lights=2, roof="#5d6166", base="sb_brown", nx=2)
    t = parapet(F, "sb_brown", z, 0.7)
    B.body("sb_brown", t, drop=0.6)
    B.roof("sb_tile", "sb_brown", t - 0.6, 2.2, "x", 0.0, y0=0.5, y1=8.0)
    for x in (0.2, 0.42, 0.58, 0.8):
        F.dormer(W * x, 1.2, t - 0.1, 1.0, 1.0, "#3a3c40", "#2f3134", depth=1.6)
    for x in (0.5, W - 0.5):
        F.chimney("sb_brown", x, 4.2, t - 0.5, t + 2.8, 0.7, 1.6, 4)
    B.done()
    # 176: taller, orange-brown, its pedimented door up steps in a low link at the west
    main = [(-1368.4, 604), (-1367, 602.3), (-1363.1, 604.9), (-1364.2, 606.3), (-1368.3, 612.2), (-1371.6, 609.5)]
    B, F, z, t = terrace(176, 1, 2, "sb_ochre", (3.2, 3.2, 2.9), None, win=(0.27, 0.73), gx=(0.27, 0.73), para=0.9, w=1.0, pots=0.12, ring=main)
    B.done()
    L = Bld(176, 0, 1, ring=[(-1370.1, 602.8), (-1368.4, 604), (-1371.6, 609.2), (-1373.7, 607.7)], name="176 link")
    LF = L.F
    fronts(LF, "sb_ochre", [(3.6, [("d", 0.5, 0.95, 2.2, "#22262b", {"up": 0.55, "steps": 3})])])
    L.body("sb_ochre", 3.6)
    k.roof("sb_slate", "sb_ochre", [gp(LF, 0, 0), gp(LF, LF.W, 0), gp(LF, LF.W, 5), gp(LF, 0, 5)], L.y + 3.6, 1.0, "x", 0.05)
    L.done()
    # 175 to 173: one brown brick, each door up three steps between black handrails
    for i, dc, dx, stl, fl in ((175, "#8e2b2a", 0.24, "ped", False), (174, "#7fa3c0", 0.76, "flat", True), (173, "#b3262c", 0.24, "flat", False)):
        hs = {175: (3.5, 2.95, 2.5), 174: (3.5, 2.95, 2.65), 173: (3.5, 2.95, 2.7)}[i]
        B, F, z, t = terrace(i, 0, 1, "sb_brown", hs, dx, dc, (0.26, 0.74), 1 - dx, side="sb_brown", style=stl, up_=0.55, steps=3, fluted=fl)
        F.pipe(B.W - 0.06, 0, t - 0.4)
        B.done()
    # 172 and 171: modern infill, two storeys and a steep roof with tall gabled dormers
    for i, a, b, n in ((172, 0, 1, 1), (171, 1, 2, 2)):
        B = Bld(i, a, b)
        F, W = B.F, B.W
        xs = (0.28, 0.74)
        dxx = 0.74 if i == 172 else 0.24
        z = fronts(F, "sb_brown", [(2.75, [("d", dxx, 0.95, 1.95, "#26282a", {"arch": "round", "style": "", "light": 0.0}), ("s", 0.28 if i == 172 else 0.72, 1.0, 1.6, 0.7)]), (2.7, [("s", x, 1.0, 1.35, 0.75) for x in xs])], None)
        F.arch_band("#a8583c", Op(W * dxx, 0.95, 0.02, 1.95, "round"), 0.23, 0.02, foot=False)
        B.body("sb_brown", z)
        B.roof("sb_slate", "sb_brown", z, 4.6, "x", 0.25, y1=6.8)
        for j in range(n):
            x, zd = W * (j + 0.5) / n, z + 1.15
            F.dormer(x, 0.75, zd, 1.1, 1.35, WHITE, "sb_slate", depth=1.6)
            F.f(WHITE, [(x - 0.7, 0.65, zd + 1.4), (x + 0.7, 0.65, zd + 1.4), (x, 0.65, zd + 2.35)])
            F.f("sb_slate", [(x - 0.8, 0.6, zd + 1.32), (x, 0.6, zd + 2.45), (x, 3.2, zd + 2.45), (x - 0.8, 3.2, zd + 1.32)][::-1])
            F.f("sb_slate", [(x, 0.6, zd + 2.45), (x + 0.8, 0.6, zd + 1.32), (x + 0.8, 3.2, zd + 1.32), (x, 3.2, zd + 2.45)][::-1])
        B.done()
    # 167: plum brick, three bays, with the wide shallow bow
    B = Bld(167, 0, 1)
    F, W = B.F, B.W
    xs = (0.18, 0.5, 0.82)
    z = fronts(F, "sb_plum", [(3.3, [("d", 0.15, 1.05, 2.4, "#17181a", {})]), (3.1, [("s", x, 1.15, 1.85, 0.6) for x in xs]), (2.6, [("s", x, 1.15, 1.4, 0.6) for x in xs])])
    bay(F, W * 0.64, 4.6, 0, 3.05, 0.6, WHITE, 0.75, bow=7)
    t = parapet(F, "sb_plum", z, 0.9)
    B.body("sb_brown", t, drop=0.7)
    for x in (0.5, W - 0.5):
        F.chimney("sb_brown", x, 3.6, t - 0.9, t + 1.6, 0.8, 1.7, 4)
    B.done()


def g_east_terrace():
    # 163: canted bay at the first floor
    B = Bld(163, 3, 0)
    F, W = B.F, B.W
    z = fronts(F, "sb_brown", [(3.1, [("d", 0.26, 1.0, 2.5, "#a02c2c", {}), ("s", 0.74, 1.05, 1.75, 0.75)]), (3.0, []), (2.6, [("s", 0.5, 1.9, 1.25, 0.6, {"nx": 3})])])
    bay(F, W * 0.5, 3.0, 3.35, 6.0, 0.75, WHITE, 0.5, lights=2)
    wall_lamp(F, 0.35, 3.1)
    t = parapet(F, "sb_brown", z, 0.9)
    B.body("sb_brown", t, drop=0.7)
    F.chimney("sb_brown", W - 0.5, 4, t - 0.9, t + 1.5, 0.7, 1.7, 4)
    B.done()
    for i, a, b, dc in ((162, 1, 2, "#2f4a7c"), (166, 1, 2, "#1f2a44")):
        B, F, z, t = terrace(i, a, b, "sb_yellow", (3.05, 2.95, 2.55), 0.76, dc, (0.26, 0.74), 0.27, side="sb_brown", pots=0.1, style="flat", dh=2.5)
        F.pipe(0.06, 0, t - 0.4)
        B.done()
    for i, a, b, dc, dx in ((164, 2, 3, "#1f2a44", 0.2), (161, 1, 2, "#17181a", 0.8)):
        B, F, z, t = terrace(i, a, b, "sb_brown", (3.0, 2.8, 2.35), dx, dc, (0.25, 0.75), 1 - dx - 0.02, para=0.75, pots=None if i == 164 else 0.12, style="flat", dh=2.45)
        B.done()
    # 165: corner of Nags Head Lane, pale shop-like ground floor with its door at the right, plain dark sashes
    B = Bld(165, 1, 2)
    F, W = B.F, B.W
    D = {"head": None, "sash": "#d8d6cc", "nx": 0, "nz": 1}
    shop(F, 0, W * 0.72, 3.0, 3.1, "sb_yellow", "#dcd8cc", "#cfcabb", [("w", 2.0)], "TEA & BREAD", "#4a4a48", mull=4, goods=["#c9c2b2", "#8d8578"])
    od = Op(W * 0.86, 0.95, 0.05, 2.1, "round")
    F.wall("sb_yellow", W * 0.72, W, -0.6, 3.1, [od])
    F.door(od, "#23262a", 0.16)
    F.arch_band("#a8583c", od, 0.23, 0.02, foot=False)
    f = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.1)
    z = fronts(f, "sb_yellow", [(3.0, [("s", x, 1.0, 1.8, 0.65, D) for x in (0.27, 0.73)]), (2.8, [("s", x, 1.0, 1.6, 0.65, D) for x in (0.27, 0.73)])], None, base=0)
    t = parapet(f, "sb_yellow", z, 0.95) + 3.1
    B.body("sb_yellow", t, drop=0.7)
    wall_lamp(F, W - 0.3, 3.2)
    F.chimney("sb_yellow", W - 0.6, 6, t - 0.9, t + 1.4, 0.8, 1.5, 3)
    B.done()


def g_pub_row():
    # the Nags Head: black pub front, two rows of dark windows in white boards above it, low hipped slates
    B = Bld(160, 3, 4)
    F, W = B.F, B.W
    f2 = B.frame(2, 3)
    f3 = B.frame(1, 2)
    f4 = B.frame(0, 1)
    F.shopfront(0, W, 3.2, "#17181a", "#1c1d1f", [("w", 1.6), ("d", 1.0), ("w", 1.6), ("d", 0.9), ("w", 1.6)], "THE NAGS HEAD", "#c23a32", dcol="#e4e2da", trim="#17181a", size=0.3, riser=0.8, fh=0.55)
    F.flowers(0.3, W - 0.3, 3.35, 0.02)
    D = {"head": None, "sash": "#26282b", "sill": "#26282b", "nx": 2, "nz": 3}
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.2)
    z = fronts(g, "sb_board", [(2.35, [("s", x, 1.05, 1.25, 0.6, D) for x in (0.2, 0.75)]), (2.45, [("s", x, 1.05, 1.25, 0.75, D) for x in (0.2, 0.75)])], None, base=0) + 3.2
    F.hanging(W - 0.15, 6.6, 0.15, 1.0, 1.0, "#e8e2d2", "", "#e8d9a8", 0.12, art=[("#6d5a48", 0.34, 0.24, 0.0, 10), ("#d8c9a0", 0.2, 0.15, 0.02, 8)])
    F.box("#c0262c", W * 0.31, W * 0.31 + 0.55, 5.7, 6.4, 0.75, -0.65, "FKLRTB")
    F.beam(IRON, (W * 0.31 + 0.28, 0, 6.45), (W * 0.31 + 0.28, -0.8, 6.45), 0.04)
    for fr, xs in ((f2, (0.5,)), (f3, (0.5,)), (f4, (0.2, 0.5, 0.8))):
        fronts(fr, "sb_board", [(3.2, [("s", x, 1.0, 1.5, 0.9, D) for x in xs]), (2.35, [("s", x, 1.0, 1.25, 0.6, D) for x in xs]), (2.45, [("s", x, 1.0, 1.25, 0.75, D) for x in xs])], None)
    B.body("sb_board", z)
    F.box("#2a2b2d", -0.3, W + 0.3, z - 0.1, z + 0.03, 0.35, 0, "FLRTB", always=True)
    B.roof("sb_slate", None, z, 1.7, "hip", 0.3, x0=-0.3, x1=W + 0.3, y0=-0.35, y1=9.0)
    k.roof("sb_slate", "sb_board", [(-1307.5, 671.6), (-1301.5, 662.2), (-1295.4, 666.5), (-1300.5, 675)], B.y + z, 1.6, "hip", 0.2)
    F.chimney("sb_brown", W * 0.5, 4.5, z + 1, z + 2.6, 1.4, 0.8, 4)
    B.done()
    # 199: narrow white weatherboard, royal blue shop
    B = Bld(199, 1, 2)
    F, W = B.F, B.W
    shop(F, 0, W, 2.95, 3.0, "sb_board", "#1f3f9a", "#1f3f9a", [("w", 1.7), ("d", 1.0), ("w", 1.0)], "GROOM & CO", "#eceae2", size=0.24, trim="#e4e4e0", dcol="#1f3f9a")
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.0)
    z = fronts(g, "sb_board", [(2.2, [("s", 0.5, 0.85, 1.4, 0.45, {"head": None, "nx": 1, "nz": 3})])], None, base=0) + 3.0
    B.body("sb_board", z)
    B.roof("sb_tile", "sb_board", z, 4.2, "x", 0.25, y1=8.0)
    F.dormer(W / 2, 0.6, z + 0.75, 1.7, 1.15, WHITE, "#55575a", depth=2.2)
    F.chimney("sb_red", 0.5, 3.6, z + 3.2, z + 5.2, 0.8, 0.8, 3)
    B.done()
    # 198 and 197: charcoal boards jettied over brick
    for i, a, b in ((198, 3, 4), (197, 0, 1)):
        B = Bld(i, a, b)
        F, W = B.F, B.W
        if i == 197:
            z = fronts(F, "sb_ochre", [(2.6, [("s", 0.76, 1.15, 1.6, 0.65, {"nx": 2}), ("s", 0.32, 1.15, 1.6, 0.65, {"nx": 2})])], None)
            xs = (0.32, 0.76)
        else:
            z = fronts(F, "sb_ochre", [(2.6, [("d", 0.5, 1.0, 2.05, "#e6e3d8", {"style": "flat", "light": 0.0}), ("s", 0.2, 1.25, 1.35, 0.8, {"nx": 2}), ("s", 0.8, 1.25, 1.35, 0.8, {"nx": 2})])], None)
            xs = (0.2, 0.55, 0.82)
        j = 0.45
        g = Frame(gp(F, -0.05, -j), gp(F, W + 0.05, -j), B.inside, B.y + z)
        fronts(g, "sb_char", [(2.6, [("s", x, 1.0, 1.4, 0.65, {"head": None}) for x in xs])], None, base=0)
        F.f("#1c1e21", [(-0.05, 0, z), (W + 0.05, 0, z), (W + 0.05, -j, z), (-0.05, -j, z)])
        for x in (-0.05, W + 0.05):
            q = [(x, 0, z), (x, -j, z), (x, -j, z + 2.6), (x, 0, z + 2.6)]
            F.f("sb_char", q if x < 1 else q[::-1])
        B.body("sb_char", z + 2.6)
        B.roof("sb_tile", "sb_char", z + 2.6, 3.3, "x", 0.35, y0=-j, y1=7.6)
        for x in ((0.5,) if i == 197 else (0.32, 0.72)):
            F.dormer(W * x, 0.75, z + 3.3, 1.25, 1.05, WHITE, "sb_tile", depth=1.9)
        F.chimney("sb_red", 0.6 if i == 198 else W - 0.6, 3.9, z + 4, z + 7.2, 0.8, 1.2, 4)
        if i == 198:              # the lower wing at the west, stepped back: brick, then boards with one small window
            q = [(-1289.7, 666.9), (-1287.2, 662.4), (-1285.6, 663.4), (-1287.4, 668.2)]
            X = Bld(198, 0, 1, y0=B.y, ring=[gp(F, W, 0.9), gp(F, W + 2.1, 0.9), gp(F, W + 2.1, 5.0), gp(F, W, 5.0)], name="198 wing")
            zz = fronts(X.F, "sb_ochre", [(2.6, [])], None)
            zz = fronts(Frame(gp(X.F, 0, 0), gp(X.F, X.W, 0), X.inside, X.y + 2.6), "sb_char", [(1.9, [("s", 0.5, 0.75, 0.95, 0.45, {"head": None, "nz": 1})])], None, base=0) + 2.6
            X.body("sb_char", zz)
            X.roof("sb_tile", None, zz, 1.3, "hip", 0.2, x0=0.0, x1=X.W + 0.25, y0=-0.25)
            X.done()
        B.done()


def g_red_pair():
    # 196 and 195: one mirrored red front with stacked white bays
    for i, a, b, bx, wx, dx, dc in ((196, 1, 2, 0.7, 0.18, 0.2, "#23402f"), (195, 0, 1, 0.3, 0.82, 0.8, "#8fa08a")):
        B = Bld(i, a, b)
        F, W = B.F, B.W
        out = bx > 0.5            # seen from the street 196 is on the right
        z = fronts(F, "sb_red", [(3.3, [("d", dx, 1.0, 2.35, dc, {})]), (3.1, [("s", wx, 1.0, 1.75, 0.65)]), (2.6, [("s", wx, 0.95, 0.85, 0.85, {"nz": 1})])])
        for z0, z1 in ((0.0, 3.0), (3.45, 6.1), (6.55, 8.75)):
            bay(F, W * bx, 2.9, z0, z1, 0.8, WHITE, 0.75 if z0 == 0 else 0.55, lights=1, base="sb_red", nx=2)
        F.box("sb_red", W * bx - 1.1, W * bx + 1.1, 2.9, 3.5, 0.62, 0, "FLR", always=True)
        F.box("sb_red", W * bx - 1.1, W * bx + 1.1, 6.0, 6.6, 0.62, 0, "FLR", always=True)
        F.cornice(WHITE, 0, W, z - 0.1, [(0.16, 0.12), (0.34, 0.14)])
        F.dentils(WHITE, 0, W, z - 0.24, 0.14)
        t = parapet(F, "sb_red", z + 0.16, 0.8)
        B.body("sb_red", t, drop=0.6)
        F.chimney("sb_red", (W - 0.5) if out else 0.5, 4.2, t - 0.9, t + 1.9, 0.8, 1.9, 5)
        if i == 196:
            wall_lamp(F, W - 0.25, 3.3)
        o = Op(0.02 if i == 196 else W - 0.02, 0.9, 0.0, 1.9, "round")
        if i == 195:              # the small passage between the two
            F.pane("#141313", o, -0.03)
            F.arch_band("#c98a6a", o, 0.2, 0.05, foot=False)
        B.done()


def g_white_houses():
    # 191: long low white weatherboard
    B = Bld(191, 0, 1)
    F, W = B.F, B.W
    D = {"head": None, "sash": "#53565a", "sill": None, "nx": 1}
    ops = [Op(W * x, w, z0, h) for x, w, z0, h in ((0.14, 1.9, 0.75, 1.55), (0.33, 1.3, 0.02, 2.2), (0.5, 1.5, 0.75, 1.55), (0.67, 1.3, 0.02, 2.2), (0.86, 1.9, 0.75, 1.55))]
    F.wall(WHITE, 0, W, -0.6, 2.8, ops, t=0.12)
    for j, o in enumerate(ops):
        if j in (1, 3):
            F.door(o, "#1a1b1d", 0.12, leaves=2)
        else:
            F.display(o, 0.12)
            F.frame(o, WHITE, 0.12, 0.06, 0.04)
            F.bars(o, WHITE, 0.12, 2, 1)
    if not k.FAR:
        n = int(W / 0.95)
        for m in range(n + 1):
            x = W * m / n
            if all(not (o.x0 - 0.05 < x < o.x1 + 0.05) for o in ops):
                F.box(WHITE, x - 0.05, x + 0.05, 0, 2.7, 0.05, 0, "FLR")
    F.box(WHITE, 0, W, 2.62, 2.85, 0.16, 0, always=True)
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 2.8)
    z = fronts(g, "sb_board", [(2.5, [("s", x, 1.05, 1.45, 0.6, D) for x in (0.14, 0.38, 0.62, 0.86)])], None, base=0) + 2.8
    B.body("sb_char", z)
    B.roof("sb_tile", "sb_char", z, 2.9, "x", 0.35, y1=8.0)
    F.chimney("sb_redbrown", W * 0.42, 5.4, z + 1.5, z + 5.0, 1.5, 0.9, 4)
    B.done()
    # 194: tall white front, broad bow, wide arched window above
    B = Bld(194, 5, 0)
    F, W = B.F, B.W
    G_ = "#7f927f"
    dm, ds = Op(W * 0.42, 1.0, 0.03, 1.95, "round"), Op(W * 0.86, 0.9, 0.03, 2.25)
    ws = [Op(W * x, 0.95, 0.85, 1.75) for x in (0.2, 0.64)]
    F.wall("sb_cream", 0, W, -0.6, 3.2, [dm, ds] + ws, t=0.12)
    F.door(dm, G_, 0.12)
    F.door(ds, G_, 0.12)
    for o in ws:                 # shuttered from inside
        F.rect(G_, o.x0, o.x1, o.z0, o.z1, 0.12)
        F.frame(o, WHITE, 0.12, 0.07, 0.04)
        F.bars(o, WHITE, 0.12, 1, 3)
        F.box("#d9d6cc", o.x0 - 0.1, o.x1 + 0.1, o.z0 - 0.1, o.z0, 0.09, 0)
    F.arch_band("#d9d3c0", dm, 0.12, 0.04)
    F.cornice("sb_cream", 0, W, 2.95, [(0.12, 0.12), (0.28, 0.14)])
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.2)
    o = Op(W / 2, 2.9, 3.75, 1.15, "seg", 0.35)
    g.wall("sb_white", 0, W, 0, 3.2, [])
    g.wall("sb_white", 0, W, 3.2, 6.2, [o])
    g.sash(o, WHITE, 3, 1, "#d9d6cc")
    bay(g, W / 2, 3.6, 0.35, 2.95, 0.8, WHITE, 0.45, bow=6)
    t = parapet(g, "sb_white", 6.2, 0.8, WHITE, WHITE) + 3.2
    B.body("sb_white", t, drop=0.6)
    F.chimney("sb_orange", W - 0.45, 3.8, t - 1, t + 2.6, 0.8, 1.3, 3)
    wall_lamp(F, 0.35, 3.7)
    B.done()
    # 193: white, two storeys, blue-gabled dormers
    B = Bld(193, 0, 1)
    F, W = B.F, B.W
    F.shopfront(0, W, 3.1, "#e4e2da", "#e4e2da", [("w", 2.2), ("d", 1.0), ("w", 2.2), ("d", 1.0), ("w", 2.0)], "THE BANKS GALLERY", "#3a4a66", dcol="#2c5a9a", trim="#e9e7df", size=0.26)
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.1)
    z = fronts(g, "sb_white", [(3.0, [("s", x, 0.95, 1.85, 0.55, {"head": None, "sash": "#5f7fa0"}) for x in (0.13, 0.38, 0.63, 0.88)])], None, base=0)
    t = parapet(g, "sb_white", z, 0.5, WHITE) + 3.1
    B.body("sb_white", t, drop=0.4)
    B.roof("sb_tile", "sb_white", t - 0.4, 2.2, "x", 0.0, y0=0.5, y1=8.0)
    for x in (0.3, 0.7):
        F.dormer(W * x, 1.5, t + 0.05, 1.1, 1.0, WHITE, "sb_tile", depth=1.7)
        F.f("#3f78b8", [(W * x - 0.65, 1.45, t + 1.12), (W * x + 0.65, 1.45, t + 1.12), (W * x, 1.45, t + 1.65)])
    B.done()
    # 192: stained yellow brick, gable to the street, two columns of turquoise windows, small balconies at the first floor
    B = Bld(192, 0, 1)
    F, W = B.F, B.W
    T = "#6fb3bd"
    V = {"head": "#7a5c42", "sash": T, "nx": 1, "nz": 1, "hh": 0.3}
    z = fronts(F, "sb_yellow", [(3.1, [("s", x, 1.15, 1.6, 0.8, V) for x in (0.27, 0.72)]), (3.0, [("s", x, 1.15, 1.95, 0.25, V) for x in (0.27, 0.72)]), (2.5, [("s", x, 1.1, 1.3, 0.6, V) for x in (0.27, 0.72)])], None)
    if not k.FAR:
        for x in (0.27, 0.72):           # double leaves behind the balcony
            F.box(T, W * x - 0.05, W * x + 0.05, 3.35, 5.3, -0.08, 0.16, "FLR")
            F.box(T, W * x - 0.57, W * x + 0.57, 3.35, 3.95, -0.1, 0.16, "FT")
            F.railing(W * x - 0.75, W * x + 0.75, 3.3, 1.0, 0.28)
        for i in range(9):               # lime and damp stains down the middle
            x, zz, ww = W * 0.5 + k.rng.uniform(-0.55, 0.55), k.rng.uniform(1.0, 6.4), k.rng.uniform(0.1, 0.32)
            F.f("sb_lime", [(x - ww, -0.012, zz), (x + ww * 0.6, -0.012, zz - 0.1), (x + ww, -0.012, zz + 1.1), (x - ww * 0.4, -0.012, zz + 1.4)])
    F.pipe(W - 0.08, 0, z)
    B.body("sb_yellow", z)
    B.roof("sb_slate", "sb_yellow", z, 2.7, "y", 0.12)
    f = Frame(gp(F, 0, -0.04), gp(F, W, -0.04), B.inside, B.y)
    if not k.FAR:
        f.sash(Op(W / 2, 1.0, z + 0.35, 1.1), T, 1, 1, "#d9d6cc", t=0.0)
    F.lantern(0.3, 4.2, 0.6, 0.9)
    B.done()


def g_bridge_east():
    # 215: dark brick, three bays
    B = Bld(215, 0, 2)
    B.skip = [(B.ring[0], B.ring[1]), (B.ring[1], B.ring[2])]
    F, W = B.F, B.W
    P2 = {"head": "#c9bfa4"}
    shop(F, 0, W * 0.58, 3.1, 3.2, "sb_dark", "#17181a", "#17181a", [("w", 1.9), ("d", 1.0), ("w", 1.4)], "BIKES & REPAIRS", "#d9d5c8")
    od, ow = Op(W * 0.7, 0.95, 0.05, 2.2), Op(W * 0.87, 1.0, 0.9, 1.4)
    F.wall("sb_white", W * 0.58, W, -0.6, 3.2, [od, ow])
    F.door(od, "#1d1f22", 0.16, light=0.35)
    F.sash(ow, "#26282b", 1, 1, WHITE)
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.2)
    z = fronts(g, "sb_dark", [(2.9, [("s", x, 1.0, 1.7, 0.65, P2) for x in (0.18, 0.5, 0.82)]), (2.5, [("s", x, 1.0, 1.35, 0.6, P2) for x in (0.18, 0.5, 0.82)])], None, base=0)
    t = parapet(g, "sb_dark", z, 0.6) + 3.2
    B.body("sb_dark", t, drop=0.5)
    F.chimney("sb_dark", 0.5, 3, t - 0.8, t + 1.6, 0.8, 1.5, 4)
    B.done()
    # 214: low blue-grey block
    B = Bld(214, 0, 1)
    F, W = B.F, B.W
    z = fronts(F, "sb_blue", [(3.0, [("s", 0.2, 1.3, 1.1, 1.1, {"head": None, "nx": 2}), ("s", 0.8, 1.3, 1.1, 1.1, {"head": None, "nx": 2}), ("d", 0.5, 1.0, 2.1, "#24282d", {"style": "", "light": 0.0})])], None)
    t = parapet(F, "sb_blue", z, 0.5, WHITE)
    B.body("sb_blue", t, drop=0.4)
    B.done()
    # 213 and 212: red pair with stone quoins; the narrow one at the right has a single window to a floor
    M = (-1186.9, 710.0)
    R3 = [(-1192.2, 709.7), M, (-1190.3, 720.1), (-1194, 719.1)]
    R2 = [M] + OUT[212][1:]
    for i, ring, sc, ink, tx, parts, xs in ((213, R3, "#23402f", "#e2dccb", "STUDIO TATTOO", [("w", 2.0), ("d", 1.0)], (0.5,)),
                                            (212, R2, "#a5302c", "#efe6d0", "NEWS & WINES", [("w", 2.0), ("d", 1.0), ("w", 2.0)], (0.27, 0.73))):
        B = Bld(i, 0, 1, ring=ring)
        F, W = B.F, B.W
        shop(F, 0, W, 3.2, 3.3, "sb_red", "#ddd0a4" if i == 212 else sc, sc, parts, tx, ink, dcol="#a5302c" if i == 212 else sc)
        g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.3)
        z = fronts(g, "sb_red", [(3.2, [("s", x, 1.2, 1.9, 0.65, {"head": None, "nx": 1, "nz": 1}) for x in xs]), (2.8, [("s", x, 1.2, 1.55, 0.6, {"head": None, "nx": 1, "nz": 1}) for x in xs])], None, base=0)
        if not k.FAR:
            for zz, hh in ((0.65, 1.9), (3.8, 1.55)):
                for x in xs:
                    for a in (W * x - 0.88, W * x + 0.6):
                        g.box("sb_stone", a, a + 0.28, zz - 0.15, zz + hh, 0.08, 0, "FLR")
                    g.box("sb_stone", W * x - 1.0, W * x + 1.0, zz + hh, zz + hh + 0.36, 0.14, 0)
                    g.box("sb_stone", W * x - 0.95, W * x + 0.95, zz - 0.27, zz - 0.1, 0.16, 0)
        g.quoins("sb_stone", 0.0, 0.0, z, 1)
        g.quoins("sb_stone", W, 0.0, z, -1)
        g.cornice(WHITE, 0, W, z, [(0.14, 0.12), (0.36, 0.16)])
        t = parapet(g, "sb_red", z + 0.28, 0.4) + 3.3
        k.body("sb_white" if i == 212 else "sb_buff", B.ring, B.y - 3, B.y + t, B.skip, cap="sb_flat")
        solid(B.ring, B.y - 3, B.y + t)
        F.chimney("sb_red", W - 0.6 if i == 213 else 0.6, 3.5, t - 0.8, t + 1.9, 0.8, 1.8, 5)
        if not k.FAR:
            for m in range(6):
                F.blob("#4a5e2e", (W - 0.6 if i == 213 else 0.6) + k.rng.uniform(-0.4, 0.4), 3.2 + k.rng.uniform(-0.8, 0.8), t + 1.5 + k.rng.uniform(0, 0.6), 0.28)
        B.done()



# ------------------------------------------------------------------ the river side, west to east

HOARD = [(-1518.4, 462.0), (-1517.3, 470.6), (-1513.6, 474.3), (-1507.4, 477.8), (-1495.1, 485.0), (-1490.2, 488.0), (-1484.6, 490.6)]
HOARD2 = [(-1477.8, 494.4), (-1473.0, 497.2)]


def gable_edge(F, z, rise, x0=0.0, x1=None, cap="sb_orange"):
    """The raised brick edge of a gable on the front of F."""
    x1 = F.W if x1 is None else x1
    m = (x0 + x1) / 2
    for p, q in (((x0 - 0.1, z - 0.1), (m, z + rise + 0.15)), ((m, z + rise + 0.15), (x1 + 0.1, z - 0.1))):
        F.f(cap, [(p[0], -0.12, p[1] - 0.05), (q[0], -0.12, q[1] - 0.05), (q[0], -0.12, q[1] + 0.2), (p[0], -0.12, p[1] + 0.2)])
        F.f("sb_cope", [(p[0], -0.12, p[1] + 0.2), (q[0], -0.12, q[1] + 0.2), (q[0], 0.25, q[1] + 0.2), (p[0], 0.25, p[1] + 0.2)])


def g_star_hill():
    # 147 to 150: one 1930s shopping block with two steep gables
    y = 5.05
    C = {"head": None, "sash": "#eceae2", "nx": 3, "nz": 2}
    for i, a, b, gable, cl, fas, tx, ink, hs in ((148, 0, 1, True, "#1a1b1d", "#1c1d20", "OFF LICENCE", "#d9d5c8", (3.3, 2.9, 2.8)), (149, 0, 1, False, "#4a3728", "#e8e6de", "CAFE", "#4a3728", (3.3, 2.9, 2.7)),
                                           (150, 1, 2, True, "#2a62b8", "#e8e6de", "PRINT & COPY", "#2a4a8a", (3.3, 2.9, 2.8))):
        B = Bld(i, a, b, y0=y)
        F, W = B.F, B.W
        shop(F, 0, W, 3.2, 3.3, "sb_redbrown", cl, fas, [("w", 2.0), ("d", 1.1), ("w", 2.0)] if i != 150 else [("w", 2.4), ("w", 2.0), ("d", 1.0)], tx, ink, trim=cl)
        g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.3)
        xs = (0.28, 0.72)
        z = fronts(g, "sb_redbrown", [(hs[1], [("s", x, 1.5, 1.35, 0.8, C) for x in xs]), (hs[2], [("s", x, 1.5, 1.35, 0.75, C) for x in xs])], None, base=0) + 3.3
        zb = hs[1] - 0.05
        if i == 148 and not k.FAR:          # a row of brick diamonds between the floors
            n = int(W / 0.62)
            for j in range(n):
                x = (j + 0.5) * W / n
                g.f("sb_orange", [(x - 0.24, -0.015, zb), (x, -0.015, zb - 0.24), (x + 0.24, -0.015, zb), (x, -0.015, zb + 0.24)])
                g.f("sb_redbrown", [(x - 0.11, -0.022, zb), (x, -0.022, zb - 0.11), (x + 0.11, -0.022, zb), (x, -0.022, zb + 0.11)])
        elif i == 149 and not k.FAR:        # a slanting herringbone course
            n = int(W / 0.2)
            for j in range(n):
                x = (j + 0.15) * W / n
                g.f("sb_orange", [(x, -0.015, zb - 0.2), (x + 0.08, -0.015, zb - 0.2), (x + 0.16, -0.015, zb), (x + 0.08, -0.015, zb)])
                g.f("sb_orange", [(x + 0.08, -0.015, zb), (x + 0.16, -0.015, zb), (x + 0.08, -0.015, zb + 0.2), (x, -0.015, zb + 0.2)])
        B.body("sb_redbrown", z)
        if gable:
            B.roof("sb_tile", "sb_redbrown", z, 4.2, "y", 0.0)
            f = Frame(gp(F, 0, -0.03), gp(F, W, -0.03), B.inside, B.y)
            o = Op(W / 2, 1.0, z + 0.6, 1.3)
            if k.FAR:
                f.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1)
            else:
                f.sash(o, "#eceae2", 2, 2, "#d9d6cc", t=0.0)
            for sg in (0, 1):            # raised brick edge to the gable
                p, q = ((-0.1, z - 0.1), (W / 2, z + 4.35)) if sg == 0 else ((W / 2, z + 4.35), (W + 0.1, z - 0.1))
                F.f("sb_orange", [(p[0], -0.12, p[1] - 0.05), (q[0], -0.12, q[1] - 0.05), (q[0], -0.12, q[1] + 0.2), (p[0], -0.12, p[1] + 0.2)])
                F.f("sb_cope", [(p[0], -0.12, p[1] + 0.2), (q[0], -0.12, q[1] + 0.2), (q[0], 0.25, q[1] + 0.2), (p[0], 0.25, p[1] + 0.2)])
        else:
            parapet(F, "sb_redbrown", z, 0.6, "sb_orange", "sb_orange")
            B.roof("sb_tile", None, z, 2.8, "x", 0.0, y0=0.6, y1=9.0)
            F.chimney("sb_redbrown", W / 2, 5.5, z + 1, z + 5.2, 1.6, 0.9, 5)
        B.done()
    B = Bld(147, 1, 0, y0=y + 0.35)          # the end on Star Hill
    F, W = B.F, B.W
    shop(F, 0, W, 3.2, 3.3, "sb_redbrown", "#3a6aa8", "#a62f2a", [("w", 2.0), ("d", 1.0), ("w", 1.6)], "KEBAB & GRILL", "#eeeade")
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.3)
    z = fronts(g, "sb_redbrown", [(2.9, [("s", x, 1.5, 1.35, 0.8, C) for x in (0.28, 0.72)]), (2.6, [("s", x, 1.5, 1.35, 0.7, C) for x in (0.28, 0.72)])], None, base=0) + 3.3
    B.body("sb_redbrown", z)
    B.roof("sb_tile", "sb_redbrown", z, 4.0, "y", 0.0)          # attic gable to the front
    f = Frame(gp(F, 0, -0.03), gp(F, W, -0.03), B.inside, B.y)
    if not k.FAR:
        f.sash(Op(W / 2, 1.0, z + 0.6, 1.2), "#eceae2", 2, 2, "#d9d6cc", t=0.0)
    gable_edge(F, z, 4.0)
    # and a broad blank gable on the flank up Star Hill
    E = Frame(B.ring[1], B.ring[2], B.inside, B.y)
    k.roof("sb_tile", "sb_redbrown", [gp(E, 0, 0), gp(E, E.W, 0), gp(E, E.W, 5.5), gp(E, 0, 5.5)], B.y + z, 3.7, "y", 0.0)
    gable_edge(E, z, 3.7, cap="sb_redbrown")
    F.chimney("sb_redbrown", W - 0.5, 5.0, z + 1.0, z + 5.0, 0.8, 1.2, 3)
    B.done()
    # 264: white painted brick with navy bays
    B = Bld(264, 1, 2, y0=4.95)
    F, W = B.F, B.W
    half = W * 0.5
    for x0, x1, cl, tx in ((0.35, half - 0.18, "#1b1c1f", "RESTAURANT"), (half + 0.18, W - 0.35, "#7c2426", "UPHOLSTERY")):
        shop(F, x0, x1, 3.3, 3.3, "sb_white", cl, cl, [("w", 2.4), ("d", 1.1), ("w", 2.4)], tx, "#e6dfc9", mull=3 if x0 > 1 else None)
    for x in (0.0, half - 0.18, W - 0.35):
        F.box("#a9cdb8", x, x + 0.35, -0.4, 3.2, 0.16, 0, "FLR", always=True)
        F.box("#1b1c1f", x, x + 0.35, 2.75, 3.3, 0.34, 0)
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.3)
    S = {"head": None, "sash": "#26282c", "sill": "#e9e8e2"}
    z = fronts(g, "sb_white", [(3.2, []), (2.8, [("s", x, 0.85, 1.3, 0.7, S) for x in (0.1, 0.28, 0.5, 0.72, 0.9)])], None, base=0) + 3.3
    for x in (0.17, 0.5, 0.83):
        bay(g, W * x, 2.7, 0.15, 2.85, 0.75, "#1d2634", 0.6, lights=2)
    F.box("sb_white", -0.05, W + 0.05, z - 0.15, z + 0.05, 0.25, 0, always=True)
    B.body("sb_white", z)
    B.roof("sb_slate", "sb_white", z, 2.0, "x", 0.15, y1=10)
    for x in (0.6, W * 0.5, W - 0.6):
        F.chimney("sb_white", x, 5, z + 0.8, z + 3.3, 0.7, 1.3, 4)
    B.done()
    # 265: 1980s flats, orange-brown brick with yellow bands
    R = OUT[265]
    t0 = k.tris()
    k.REAR = None
    y0 = 5.05
    for a, b in ((0, 1), (6, 7)):
        F = Frame(R[a], R[b], mid(R), y0)
        W = F.W
        z = 0.0
        YB = "#b0955c"
        for f in range(4):
            ops = [Op(W * x, 1.35, z + 0.85, 1.3) for x in (0.19, 0.81)]
            F.wall("sb_ochre", 0, W, z - (0.6 if f == 0 else 0), z + 2.75, ops, t=0.1)
            for o in ops:
                F.sash(o, "#e6e4dc", 0, 0, None, t=0.1)
                F.bars(o, "#3a2a20", 0.08, 1, 0, 0.09)
                F.frame(o, "#3a2a20", 0.08, 0.05, 0.05)
                F.box(YB, o.x0 - 0.15, o.x1 + 0.15, o.z1, o.z1 + 0.22, 0.015, 0, "F")
            F.box(YB, 0, W, z + 2.38, z + 2.6, 0.015, 0, "F", always=True)
            z += 2.75
        # brown canted bay tower up the middle
        c, hw = W * 0.5, 1.15
        for f in range(4):
            zz = f * 2.75
            pts = [(c - hw, 0.0), (c - hw + 0.4, -0.65), (c + hw - 0.4, -0.65), (c + hw, 0.0)]
            for j, (p, q) in enumerate(zip(pts, pts[1:])):
                X = Frame(gp(F, *p), gp(F, *q), gp(F, c, 3), y0)
                X.rect("#4a3226", 0, X.W, zz - 0.3, zz + 2.75)
                n = 2 if j == 1 else 1
                for m in range(n):
                    x0, x1 = X.W * m / n + 0.07, X.W * (m + 1) / n - 0.07
                    X.rect("#e6e4dc", x0, x1, zz + 0.95, zz + 2.25, -0.01)
                    X.rect(("rc_glass", "#ffb060" if (f + j) % 3 == 0 else "#000000"), x0 + 0.05, x1 - 0.05, zz + 1.0, zz + 2.2, -0.02)
        k.face("#4a3226", [F.at(x, y, z) for x, y in ((c - hw, 0), (c - hw + 0.4, -0.65), (c + hw - 0.4, -0.65), (c + hw, 0))])
        k.roof("sb_slate", "sb_ochre", [gp(F, 0, 0), gp(F, W, 0), gp(F, W, 14), gp(F, 0, 14)], y0 + z, 3.0, "y", 0.3)
        o = Op(c, 2.2, z + 0.35, 0.5, "round")
        F.arch_band(YB, o, 0.25, 0.02, foot=False)
        allround([gp(F, 0, 0.12), gp(F, W, 0.12), gp(F, W, 14), gp(F, 0, 14)], "sb_ochre", y0, 4, 2.75, 3.6, 1.4, 1.3, "#3a2a20", para=0.02, band=YB)
        k.REAR = None
    back = [(-1503.0, 514.5), (-1486.5, 521.5), (-1491.6, 541.5), (-1500.1, 537.5), (-1514.1, 529.3), (-1514.6, 530.5), (-1521, 527.9), (-1513.1, 511.6)]
    allround(back, "sb_ochre", y0, 6, 2.75, 3.4, 1.5, 1.3, "#3a2a20", roof="sb_flat", band="#b0955c")
    # the front wall with its black rail panels, hedge behind
    a, b = (-1508.5, 494.6), (-1478.0, 510.3)
    F = Frame(a, b, (-1500, 515), y0)
    n = 9
    for i in range(n):
        x0, x1 = F.W * i / n, F.W * (i + 1) / n
        if 3 <= i <= 4:
            continue
        F.box("sb_redbrown", x0, x0 + 0.45, -0.5, 1.85, 0.12, 0.3, "FKLRT", always=True)
        F.box("sb_redbrown", x0 + 0.45, x1, -0.5, 1.0, 0.0, 0.22, "FKT", always=True)
        F.box("sb_hedge", x0 + 0.3, x1, 0.4, 1.75, -0.4, 1.2, "FKLRT", always=True)
        if not k.FAR:
            for m in range(8):
                F.beam(IRON, (x0 + 0.6 + (x1 - x0 - 0.7) * m / 7, 0.1, 1.0), (x0 + 0.6 + (x1 - x0 - 0.7) * m / 7, 0.1, 1.7), 0.025)
            F.beam(IRON, (x0 + 0.45, 0.1, 1.68), (x1, 0.1, 1.68), 0.04)
        col((*gp(F, x0, 0), y0), (*gp(F, x1, 0), y0), (*gp(F, x1, 0), y0 + 1.8), (*gp(F, x0, 0), y0 + 1.8))
    k.COUNT.append(["265", k.tris() - t0])
    # 724: brown tiled house behind, on Star Hill
    B = Bld(724, 1, 2, y0=6.7)
    F, W = B.F, B.W
    z = fronts(F, "sb_redbrown", [(2.9, [("d", 0.5, 1.0, 2.1, "#26303a", {"style": "flat"}), ("s", 0.2, 1.5, 1.3, 0.8, C), ("s", 0.8, 1.5, 1.3, 0.8, C)]), (2.7, [("s", x, 1.5, 1.2, 0.8, C) for x in (0.18, 0.5, 0.82)])], None)
    B.body("sb_redbrown", z)
    B.roof("sb_tile", "sb_redbrown", z, 3.6, "x", 0.3)
    for x in (0.4, W - 0.4):
        F.chimney("sb_redbrown", x, B.D / 2, z + 1.5, z + 5.2, 0.7, 1.4, 4)
    B.done()
    # 812: the old hall on Star Hill, three narrow ornate bays, with the separate houses each side of it
    B = Bld(812, 0, 1, y0=8.6)
    F, W = B.F, B.W
    S = "sb_cream"
    top = 11.6
    part = lambda x0, x1, dy: Frame(gp(F, x0, 0), gp(F, x1, 0), B.inside, B.y + dy)
    h0, h1 = 13.2, 23.6
    # two brown brick houses on the uphill side
    for x0, x1, dy in ((0.0, 6.6, 1.1), (6.6, h0, 0.55)):
        f = part(x0, x1, dy)
        w = f.W
        A = {"arch": "seg", "rise": 0.3, "head": None, "nx": 2, "nz": 1, "sill": WHITE}
        od = Op(w * 0.82, 1.0, 0.45, 2.2, "round")
        fl = [(3.7, [("s", 0.36, 1.7, 1.75, 1.0, A), ("o", od)]), (3.2, [("s", 0.36, 1.5, 1.5, 0.75, A)] + ([("s", 0.82, 1.0, 1.5, 0.75, A)] if x0 == 0 else [])), (2.6, [("s", 0.36, 1.4, 1.1, 0.6, dict(A, rise=0.15))])]
        z = fronts(f, "sb_brown", fl, None)
        for o in (Op(w * 0.36, 1.7, 1.0, 1.75, "seg", 0.3), Op(w * 0.36, 1.5, 4.45, 1.5, "seg", 0.3), Op(w * 0.36, 1.4, 7.5, 1.1, "seg", 0.15)):
            f.arch_band(WHITE, o, 0.32, 0.14, foot=False)
            f.box(WHITE, o.x0 - 0.36, o.x1 + 0.36, o.z1 - 0.12, o.z1 + 0.02, 0.16, 0)
        arch_case(f, od, "#1d1e20", WHITE, 0.3, 0.45, 0.36)
        for s in range(3):
            f.box("sb_cope", od.x0 - 0.3, od.x1 + 0.3, -1.0, 0.45 - 0.15 * s, 0.4 + 0.28 * (s + 1), -0.4 - 0.28 * s if s else 0, "FLRT")
        f.box("#2c2d2f", 0, od.x0 - 0.4, -1.0, 0.75, 0.03, 0, "FT")
        f.railing(0.1, od.x0 - 0.4, 0.0, 1.05, 1.3, IRON, 0.16, floor=False)
        f.rect("sb_brown", 0, w, z, top - dy)
        f.box("sb_cope", 0, w, top - dy, top - dy + 0.1, 0.08, 0.3, "FKLRT", always=True)
        f.chimney("sb_brown", 0.5, 3.5, top - dy - 1, top - dy + 1.6, 0.8, 1.8, 4)
    # the hall
    f = part(h0, h1, 0.0)
    w = f.W
    L = w / 3
    cs = [L * (i + 0.5) for i in range(3)]
    z1, z2, z3 = 4.3, 8.2, 11.3
    ops0 = [Op(c + d, 0.72, 1.0, 2.35) for c in (cs[0], cs[2]) for d in (-0.86, 0.0, 0.86)]
    f.wall("sb_orange", 0, w, -1.2, z1, ops0, t=0.22)
    for i, o in enumerate(ops0):
        f.sash(o, "#ecebe4", 0, 1, None, t=0.22)
    for c in (cs[0], cs[2]):
        for d in (-1.29, -0.43, 0.43, 1.29):          # white posts of the three-light window
            f.cyl("#ecebe4", c + d, 0.04, 1.0, 3.2, 0.08, 0.07, 8)
            f.box("#ecebe4", c + d - 0.12, c + d + 0.12, 3.15, 3.4, 0.12, 0)
        f.box("#ecebe4", c - 1.45, c + 1.45, 3.35, 3.6, 0.14, 0)
        f.box("#ecebe4", c - 1.45, c + 1.45, 0.85, 1.0, 0.16, 0)
    ops1 = [Op(cs[0], 1.5, z1 + 0.45, 2.1, "seg", 0.35), Op(cs[1], 1.7, z1 + 0.9, 1.35, "round"), Op(cs[2], 1.5, z1 + 0.45, 2.1, "seg", 0.35)]
    f.wall("sb_orange", 0, w, z1, z2, ops1, t=0.2)
    for i, o in enumerate(ops1):
        f.sash(o, "#ecebe4", 1, 1, None, t=0.2)
        f.arch_band(S, o, 0.32, 0.14)
        f.box(S, o.cx - 0.2, o.cx + 0.2, o.top + 0.02, o.top + 0.55, 0.26, 0)
    ops2 = [Op(c + d, 0.72, z2 + 0.75, 1.55) for c in cs for d in (-0.45, 0.45)]
    f.wall("sb_orange", 0, w, z2, z3, ops2, t=0.18)
    for o in ops2:
        f.sash(o, "#ecebe4", 0, 1, None, t=0.18)
    for c in cs:
        for d in (-1.05, 0.0, 1.05):
            f.box(S, c + d - (0.17 if d else 0.09), c + d + (0.17 if d else 0.09), z2 + 0.55, z2 + 2.45, 0.14, 0, "FLR")
        f.box(S, c - 1.35, c + 1.35, z2 + 2.4, z2 + 2.75, 0.24, 0, always=True)
        f.box(S, c - 1.35, c + 1.35, z2 + 0.4, z2 + 0.65, 0.22, 0)
    for x in (0.2, L, 2 * L, w - 0.2):
        f.box(S, x - 0.17, x + 0.17, -0.8, z3, 0.13, 0, "FLR", always=True)
        for zz in (z1 - 0.3, z2 - 0.3, z3 - 0.3):
            f.box(S, x - 0.26, x + 0.26, zz, zz + 0.3, 0.24, 0)
    for zz in (z1 - 0.1, z2 - 0.2, z3 - 0.05):
        f.box(S, 0, w, zz, zz + 0.24, 0.17, 0, "FTB", always=True)
    for i, c in enumerate(cs):
        if i == 1:                 # triangular pediment on a cream attic
            f.box(S, c - 1.3, c + 1.3, z3, z3 + 1.1, 0.1, 0.4, "FKLR", always=True)
            f.box(S, c - 1.6, c + 1.6, z3 + 1.1, z3 + 1.3, 0.35, 0.4, "FKLRTB", always=True)
            pediment(f, c - 1.6, c + 1.6, z3 + 1.3, 0.85, 0.35, S)
            f.f(S, [(c + 1.6, 0.4, z3 + 1.3), (c - 1.6, 0.4, z3 + 1.3), (c, 0.4, z3 + 2.15)])
        else:                      # round eye in a scrolled gable
            pts = [(c - 1.55, z3 + 0.1), (c + 1.55, z3 + 0.1), (c + 1.45, z3 + 0.45), (c + 1.0, z3 + 0.7)] + [(c + 0.95 * math.cos(t * math.pi / 8), z3 + 1.0 + 0.95 * math.sin(t * math.pi / 8)) for t in range(9)] + [(c - 1.0, z3 + 0.7), (c - 1.45, z3 + 0.45)]
            f.f(S, [(x, -0.12, zz) for x, zz in pts])
            f.f(S, [(x, 0.35, zz) for x, zz in pts[::-1]])
            for p, q in zip(pts[1:], pts[2:] + pts[:1]):
                f.f(S, [(p[0], -0.12, p[1]), (p[0], 0.35, p[1]), (q[0], 0.35, q[1]), (q[0], -0.12, q[1])])
            f.disc("#c9bfa0", c, z3 + 0.98, 0.66, 0.66, 0.2, 16, 0.1)
            f.disc(("rc_glass", "#ffb060"), c, z3 + 0.98, 0.48, 0.48, 0.215, 16, 0.02)
            f.box(S, c - 0.12, c + 0.12, z3 + 1.85, z3 + 2.2, 0.16, 0.2)
            # iron balcony on scrolled brackets
            f.box(S, c - L / 2 + 0.15, c + L / 2 - 0.15, z1 + 0.12, z1 + 0.3, 1.0, 0, "FLRTB", always=True)
            f.railing(c - L / 2 + 0.2, c + L / 2 - 0.2, z1 + 0.3, 1.0, 0.95, IRON, 0.16, floor=False)
            for d in (-0.9, 0.0, 0.9):
                f.beam(IRON, (c + d, -0.02, z1 - 0.7), (c + d, -0.85, z1 + 0.1), 0.08)
            f.railing(c - L / 2 + 0.1, c + L / 2 - 0.1, -0.1, 1.05, 1.5, IRON, 0.16, floor=False)
    c = cs[1]                      # the cream porch, standing forward
    po = 1.5
    X = Frame(gp(f, c - L / 2 - 0.1, -po), gp(f, c + L / 2 + 0.1, -po), B.inside, f.y0)
    ow, od = Op(X.W * 0.3, 0.8, 0.9, 1.2), Op(X.W * 0.7, 1.05, 0.05, 2.35)
    zp = z1 - 0.35
    X.wall(S, 0, X.W, -1.2, zp, [ow, od], t=0.2)
    X.sash(ow, "#8d8a80", 0, 0, None, t=0.2)
    X.door(od, "#2a2c30", 0.2, light=0.4)
    for x0, x1, zz in ((-0.08, X.W + 0.08, 3.35), (-0.2, X.W + 0.2, zp)):
        X.box(S, x0, x1, zz, zz + 0.25, 0.22, po, "FLRTB", always=True)
    X.box(S, 0, X.W, zp + 0.25, zp + 0.42, 0.05, 0.25, "FKLRT", always=True)      # balustrade over the porch
    X.box(S, -0.05, X.W + 0.05, zp + 0.98, zp + 1.12, 0.1, 0.3, "FKLRTB", always=True)
    for x in (0.18, X.W * 0.5, X.W - 0.18):
        X.box(S, x - 0.18, x + 0.18, zp + 0.42, zp + 0.98, 0.05, 0.22, "FKLR", always=True)
    for i in range(12):
        x = 0.5 + (X.W - 1.0) * i / 11
        if abs(x - X.W * 0.5) > 0.25:
            X.cyl(S, x, 0.08, zp + 0.42, zp + 0.98, 0.065, 0.045, 6)
    for sd in (0, X.W):
        q = [(sd, po, -1.2), (sd, 0, -1.2), (sd, 0, zp), (sd, po, zp)]
        X.f(S, q if sd == 0 else q[::-1])
    X.disc("#b9a985", X.W * 0.3, 2.72, 0.42, 0.42, 0.1, 16, 0.08)
    X.disc("#d8cfb4", X.W * 0.3, 2.75, 0.24, 0.24, 0.12, 16, 0.02)
    X.rect("#5a564c", X.W * 0.62, X.W * 0.78, 2.75, 3.2, -0.012)
    for x in (0.12, X.W * 0.5, X.W - 0.12):
        X.box(S, x - 0.12, x + 0.12, -0.8, 3.35, 0.1, 0, "FLR")
    solid([gp(X, 0, 0), gp(X, X.W, 0), gp(X, X.W, po), gp(X, 0, po)], B.y - 1, B.y + z1)
    f.rect("sb_orange", 0, w, z3, top)
    # downhill: a house in dull purple paint, then brown brick
    for x0, x1, m, dy, hs, wc in ((h1, h1 + 5.8, "#7d5a66", -0.9, (3.5, 3.1, 2.5), WHITE), (h1 + 5.8, W, "sb_brown", -1.5, (3.4, 3.0, 2.4), None)):
        f = part(x0, x1, dy)
        xs = (0.3, 0.74) if x0 == h1 else (0.17, 0.4, 0.63, 0.86)
        A = {"arch": "seg", "rise": 0.25, "head": wc, "nx": 1, "nz": 1} if wc else {"nx": 1, "nz": 3}
        fl = [(hs[0], [("d", xs[0], 1.0, 2.2, "#26282b", {"style": "flat"})] + [("s", x, 1.15, 1.7, 0.85, A) for x in xs[1:]]), (hs[1], [("s", x, 1.1, 1.6, 0.7, A) for x in xs]), (hs[2], [("s", x, 1.05, 1.15, 0.6, A) for x in xs])]
        z = fronts(f, m, fl, HEAD if not wc else None)
        if wc:
            f.railing(f.W * 0.5, f.W - 0.2, hs[0] + 0.5, 1.0, 0.8)
        parapet(f, m, z, 0.9)
        f.chimney("sb_brown", f.W - 0.5, 4, z, z + 2.8, 0.8, 1.6, 4)
        qd = [gp(f, 0, 0.02), gp(f, f.W, 0.02), gp(f, f.W, 9), gp(f, 0, 9)]
        k.body("sb_brown", qd, B.y - 3, B.y + dy + z + 0.3, [(qd[0], qd[1])])
        k.face("sb_flat", [k.wpt(*p, B.y + dy + z + 0.25) for p in k._ccw(qd)])
        solid(qd, B.y - 3, B.y + dy + z)
    qd = [gp(F, 0, 0.02), gp(F, h1, 0.02), gp(F, h1, 11.5), gp(F, 0, 11.5)]
    k.body("sb_brown", qd, B.y - 3, B.y + top, [(qd[0], qd[1])])
    k.face("sb_flat", [k.wpt(*p, B.y + top - 0.4) for p in k._ccw(qd)])
    solid(qd, B.y - 3, B.y + top)
    allround([B.ring[3], B.ring[4], B.ring[5], B.ring[6]], "sb_brown", B.y, 2, 3.1, 3.6, 1.2, 1.5, "#dcd9cf")
    B.done()


def g_north_west():
    # the cleared site: teal hoarding with white strips, shrubs behind
    for a, b in list(zip(HOARD, HOARD[1:])) + [tuple(HOARD2)]:
        F = Frame(a, b, (-1495, 470), 4.95)
        F.box("#1f5c60", 0, F.W, -0.8, 2.4, 0.04, 0.04, "FKT", always=True)
        F.box("#e6e8e6", 0, F.W, 2.28, 2.45, 0.06, 0.06, "FKTB", always=True)
        F.box("#e6e8e6", 0, F.W, 0.0, 0.16, 0.06, 0, "FTB", always=True)
        col((*a, 4), (*b, 4), (*b, 7.4), (*a, 7.4))
        n = int(F.W / 1.1)
        for i in range(n):
            F.blob(k.rng.choice(["#4e6b34", "#5d7a3b", "#41592c"]), (i + 0.5) * F.W / n, 0.7 + k.rng.uniform(-0.2, 0.4), 2.25 + k.rng.uniform(-0.3, 0.3), k.rng.uniform(0.3, 0.55))
    # 146: Victorian public building: tall hipped roof with eaves, a rear wing, a square tower at the west
    B = Bld(146, 9, 0)
    B.skip = [(B.ring[9], B.ring[0])]
    F, W = B.F, B.W
    S = {"head": "#ded6c2", "nx": 0, "nz": 1, "hh": 0.34, "splay": 0.0, "hout": 0.06, "sill": "#ded6c2"}
    bands = (0.5, 3.6, 4.2, 7.2)
    dp = Op(W * 0.92, 1.3, 0.05, 1.9, "point", 1.0)
    pr = lambda cs, w: [c + d / w for c in cs for d in (-0.5, 0.5)]      # windows go in pairs under one stone head
    z = fronts(F, "sb_orange", [(4.2, [("s", x, 0.82, 2.1, 1.0, S) for x in pr((0.13, 0.42, 0.7), W)] + [("o", dp)]), (3.9, [("s", x, 0.82, 1.9, 0.9, S) for x in pr((0.13, 0.42, 0.7), W)] + [("s", 0.92, 0.9, 1.9, 0.9, S)])], None)
    F.door(dp, "#27323a", 0.16, leaves=2, light=0.3)
    F.arch_band("#ded6c2", dp, 0.3, 0.08)
    if not k.FAR:
        for zz, hh in ((1.0, 2.1), (5.1, 1.9)):
            for c in (0.13, 0.42, 0.7):
                for a in (W * c - 1.12, W * c - 0.09, W * c + 0.92):
                    F.box("#ded6c2", a, a + 0.18, zz - 0.05, zz + hh, 0.05, 0, "FLR")
    E = B.frame(8, 9)
    fronts(E, "sb_orange", [(4.2, [("s", x, 1.1, 2.1, 1.0, S) for x in (0.12, 0.32, 0.7, 0.88)]), (3.9, [("s", x, 1.1, 1.9, 0.9, S) for x in (0.12, 0.32, 0.7, 0.88)])], None)
    for f in (F, E):
        for zz in bands:                        # dark patterned courses
            f.box("sb_band", 0, f.W, zz, zz + 0.12, 0.015, 0, "F", always=True)
            if not k.FAR:
                f.box("sb_band", 0, f.W, zz + 0.38, zz + 0.46, 0.015, 0, "F", always=True)
                n = int(f.W / 0.45)
                for j in range(n):
                    x = (j + 0.5) * f.W / n
                    f.f("sb_band", [(x - 0.13, -0.015, zz + 0.25), (x, -0.015, zz + 0.12), (x + 0.13, -0.015, zz + 0.25), (x, -0.015, zz + 0.38)])
    B.body("sb_orange", z)
    for q, r in ((B.quad(-0.5, W + 0.5, -0.5, 8.0), 4.6), (B.quad(5.2, W + 0.35, 6.5, 16.2), 4.2)):
        k.roof("sb_tile", None, q, B.y + z, r, "hip", 0.0)
        k.face("#3a332c", [k.wpt(*p, B.y + z - 0.02) for p in k._ccw(q)[::-1]])
        for i in range(4):
            p, s = k._ccw(q)[i], k._ccw(q)[(i + 1) % 4]
            k.face("#3a332c", [k.wpt(*p, B.y + z - 0.18), k.wpt(*s, B.y + z - 0.18), k.wpt(*s, B.y + z), k.wpt(*p, B.y + z)])
    F.dentils("#ded6c2", 0, W, z - 0.35, 0.22, 0.2)
    for x, y, h, n in ((W * 0.3, 3.7, 6.8, 6), (W * 0.62, 3.7, 7.0, 7), (W * 0.93, 12.5, 7.2, 5)):
        F.chimney("sb_orange", x, y, z + 1, z + h, 2.2 if y < 5 else 0.9, 0.9, n)
    tx, ty, tw, td = -0.15, 8.3, 1.98, 2.8
    F.box("sb_orange", tx - tw, tx + tw, z - 0.1, z + 4.2, -(ty - td), ty + td, "FKLR", always=True)
    for zz in (z + 0.9, z + 3.0):
        F.box("sb_band", tx - tw - 0.02, tx + tw + 0.02, zz, zz + 0.3, -(ty - td - 0.02), ty + td + 0.02, "FKLR", always=True)
    if not k.FAR:
        T = Frame(gp(F, tx - tw, ty + td), gp(F, tx - tw, ty - td), gp(F, tx, ty), B.y)
        T2 = Frame(gp(F, tx - tw, ty - td), gp(F, tx + tw, ty - td), gp(F, tx, ty), B.y)
        for t_ in (T, T2):
            for d in (-0.55, 0.55):
                o = Op(t_.W / 2 + d, 0.6, z + 1.5, 1.1, "round")
                t_.pane(("rc_glass", "#000000"), o, -0.03)
                t_.arch_band("#ded6c2", o, 0.14, 0.07)
    F.box("#ded6c2", tx - tw - 0.3, tx + tw + 0.3, z + 4.2, z + 4.5, -(ty - td - 0.3), ty + td + 0.3, "FKLRTB", always=True)
    q0 = [(tx - tw - 0.25, ty - td - 0.25), (tx + tw + 0.25, ty - td - 0.25), (tx + tw + 0.25, ty + td + 0.25), (tx - tw - 0.25, ty + td + 0.25)]
    q1 = [(tx - 0.7, ty - 1.4), (tx + 0.7, ty - 1.4), (tx + 0.7, ty + 1.4), (tx - 0.7, ty + 1.4)]
    for i in range(4):
        a, b, c, d = q0[i], q0[(i + 1) % 4], q1[(i + 1) % 4], q1[i]
        F.f("sb_tile", [(*a, z + 4.5), (*b, z + 4.5), (*c, z + 9.0), (*d, z + 9.0)])
    F.f("sb_flat", [(*p, z + 9.0) for p in q1])
    if not k.FAR:
        for i in range(4):
            a, b = q1[i], q1[(i + 1) % 4]
            F.beam(IRON, (*a, z + 9.4), (*b, z + 9.4), 0.05)
            F.beam(IRON, (*a, z + 9.0), (*a, z + 9.7), 0.06)
    B.done()
    # 144: one outline, three looks
    B = Bld(144, 1, 2)
    F, W = B.F, B.W
    T = {"head": None, "nx": 1, "nz": 1, "sash": "#e6e3d8", "sill": "#e0d6bd"}
    # west: showy brick and stone corner with royal blue piers and greenish glass
    a, b = 0.0, 12.5
    BL = "#2c3a86"
    gl = [Op(1.75, 1.9, 0.75, 2.35), Op(5.65, 4.2, 0.75, 2.35), Op(10.35, 3.3, 0.75, 2.35)]
    F.wall(BL, a, b, -2.0, 3.4, gl, t=0.15)
    for o in gl:
        F.rect(("rc_inside", "#6d8078"), o.x0, o.x1, o.z0, o.z1, 0.15)
        F.frame(o, "#dfe0da", 0.15, 0.07, 0.05)
        F.bars(o, "#dfe0da", 0.15, 1 if o.w < 2 else 2, 0, 0.05)
        F.rect("#dfe0da", o.x0, o.x1, 2.55, 2.61, 0.09)
        F.box("#dfe0da", o.x0 - 0.1, o.x1 + 0.1, 0.65, 0.75, 0.1, 0)
    for x in (a, 2.95, 8.05, b - 0.45):
        F.box(BL, x, x + 0.45, -0.5, 3.4, 0.12, 0, "FLR", always=True)
    F.box(WHITE, a, b, 3.35, 3.95, 0.2, 0, always=True)
    F.box(WHITE, a - 0.1, b, 3.95, 4.05, 0.36, 0, always=True)
    F.text("CARPETS & FLOORING", (a + b) / 2, 3.65, 0.22, 0.32, "#8f98b0", 9.5)
    z = 4.0
    for h, wh in ((3.4, 1.9), (3.2, 1.6)):
        ops = [Op(a + (b - a) * c + d, w, z + 0.75, wh) for c, w in ((0.17, 0.85), (0.82, 1.35)) for d in (-w / 2 - 0.07, w / 2 + 0.07)]
        F.wall("sb_orange", a, b, z, z + h, ops)
        for o in ops:
            F.sash(o, "#e6e3d8", 0, 1, None)
        for c, w in ((0.17, 0.85), (0.82, 1.35)):
            m_, e_ = a + (b - a) * c, w + 0.14
            F.box("sb_stone", m_ - e_ - 0.12, m_ + e_ + 0.12, z + 0.75 + wh, z + 1.1 + wh, 0.1, 0, "FLRT")
            F.box("sb_stone", m_ - e_ - 0.12, m_ + e_ + 0.12, z + 0.55, z + 0.75, 0.12, 0, "FLRT")
            for q, qw in ((m_ - e_ - 0.1, 0.17), (m_ - 0.07, 0.14), (m_ + e_ - 0.07, 0.17)):
                F.box("sb_stone", q, q + qw, z + 0.75, z + 0.75 + wh, 0.05, 0, "FLR")
        F.box("sb_stone", a, b, z + h - 0.25, z + h, 0.12, 0, "FTB", always=True)
        z += h
    aw = Op((a + b) / 2, 1.9, 8.1, 0.95, "round")          # big arched window under the gable
    if not k.FAR:
        F.pane(("rc_glass", "#ffb060"), aw, -0.03)
        F.frame(aw, "#e6e3d8", -0.03, 0.08, 0.03)
        F.bars(aw, "#e6e3d8", -0.03, 2, 1)
        F.arch_band("sb_stone", aw, 0.3, 0.14)
        F.f("sb_stone", [((a + b) / 2 - 1.5, -0.6, 7.45), ((a + b) / 2 + 1.5, -0.6, 7.45), ((a + b) / 2, -0.6, 8.05)])
    bay(F, (a + b) / 2, 3.4, 4.05, 7.3, 0.8, "#dccfae", 0.7, lights=2, nz=1, sash="#e6e3d8")
    m = (a + b) / 2
    F.box("sb_orange", m - 2.0, m + 2.0, z, z + 1.6, 0.05, 0.4, "FKLR", always=True)
    F.f("sb_orange", [(m - 2.0, -0.05, z + 1.6), (m + 2.0, -0.05, z + 1.6), (m, -0.05, z + 3.3)])
    F.f("sb_orange", [(m + 2.0, 0.4, z + 1.6), (m - 2.0, 0.4, z + 1.6), (m, 0.4, z + 3.3)])
    for sg in (-1, 1):
        q = [(m + sg * 2.15, -0.12, z + 1.5), (m, -0.12, z + 3.35), (m, 0.45, z + 3.35), (m + sg * 2.15, 0.45, z + 1.5)]
        F.f("sb_stone", q[::-1] if sg < 0 else q)
    ow = Op(m, 1.2, z + 0.5, 1.0, "round")
    if not k.FAR:
        F.pane(("rc_glass", "#000000"), ow, -0.07)
        F.arch_band("sb_stone", ow, 0.25, 0.12)
        for x in (a + 0.3, m - 2.0, m, m + 2.0, b - 0.3):
            F.cyl("sb_stone", x, 0.1, z + (3.3 if x == m else 1.0 if abs(x - m) > 3 else 1.6), z + (3.9 if x == m else 1.6 if abs(x - m) > 3 else 2.2), 0.24, 0.12, 8)
    for x0, x1 in ((a, m - 2.0), (m + 2.0, b)):
        F.box("sb_stone", x0, x1, z, z + 0.95, 0.03, 0.25, "FKLRT", always=True)
        for i in range(int((x1 - x0) / 0.5)):
            if not k.FAR:
                F.rect("#7d5a44", x0 + 0.15 + i * 0.5, x0 + 0.4 + i * 0.5, z + 0.25, z + 0.7, -0.04)
    big = z
    # middle: four bays of wide dark glass between grey piers, white fascia on scrolled brackets, arched windows in pairs,
    # and a black metal storey with dormers over the brick cornice
    c = 29.2
    L = (c - b) / 4
    GR = "#4a4d52"
    ops = [Op(b + L * (i + 0.5), L - 0.62, 0.8, 2.45) for i in range(4)]
    F.wall(GR, b, c, -2.0, 3.35, ops, t=0.25)
    for o in ops:
        F.rect(("rc_inside", "#22332d"), o.x0, o.x1, o.z0, o.z1, 0.25)
        F.frame(o, "#26292c", 0.25, 0.07, 0.05)
        F.bars(o, "#26292c", 0.25, 3, 0, 0.05)
        F.rect("#26292c", o.x0, o.x1, 1.35, 1.42, 0.2)
        F.box("#3a3d42", o.x0, o.x1, -0.1, 0.8, -0.1, 0.25, "FT")
    F.box(WHITE, b, c, 3.35, 4.1, 0.16, 0, always=True)
    F.box(WHITE, b, c, 4.1, 4.25, 0.42, 0, always=True)
    F.text("SIXTH FORM", b + L * 1.5, 3.73, 0.18, 0.36, "#6a6d72", L - 0.8)
    F.text("ANNEXE", b + L * 2.5, 3.73, 0.18, 0.36, "#6a6d72", L - 0.8)
    for i in range(5):
        x = min(max(b + L * i, b + 0.31), c - 0.31)
        F.box(GR, x - 0.31, x + 0.31, -0.5, 2.75, 0.2, 0, "FLRT", always=True)
        F.box(WHITE, x - 0.24, x + 0.24, 2.75, 4.35, 0.3, 0, "FLRTB", always=True)
        if not k.FAR:
            for zz, r in ((3.95, 0.2), (3.0, 0.14)):         # scrolls
                n = 10
                p = [(-0.34 - r * math.cos(2 * math.pi * j / n), zz + r * math.sin(2 * math.pi * j / n)) for j in range(n)]
                for sg, xx in ((-1, x - 0.26), (1, x + 0.26)):
                    F.f(WHITE, [(xx, y_, z_) for y_, z_ in (p if sg > 0 else p[::-1])])
                for (y0_, z0_), (y1_, z1_) in zip(p, p[1:] + p[:1]):
                    F.f(WHITE, [(x - 0.26, y1_, z1_), (x + 0.26, y1_, z1_), (x + 0.26, y0_, z0_), (x - 0.26, y0_, z0_)])
    z = 4.25
    ops = [Op(b + (c - b) * (i + 0.5) / 8, 1.5, z + 0.85, 1.15, "seg", 0.5) for i in range(8)]
    F.wall("sb_orange", b, c, z, z + 3.35, ops, t=0.2)
    for o in ops:
        F.sash(o, "#ecebe4", 2, 1, "#e0d6bd", t=0.2)
        F.arch_band("sb_orange", o, 0.28, 0.05, foot=False)
        F.box("sb_orange", o.cx - 0.13, o.cx + 0.13, o.top, o.top + 0.42, 0.12, 0)
    for i in range(5):
        x = min(max(b + L * i, b + 0.2), c - 0.2)
        F.box("sb_orange", x - 0.2, x + 0.2, z, z + 3.35, 0.08, 0, "FLR")
    F.cornice("sb_orange", b, c, z + 3.0, [(0.12, 0.14), (0.24, 0.14), (0.38, 0.14)], ret=False)
    F.dentils("sb_orange", b, c, z + 2.84, 0.16, 0.16, 0.14, 0.34)
    zm = z + 3.42
    k.roof("#26282b", None, B.quad(b + 0.02, c - 0.02, 0.35, 11), B.y + zm, 3.0, "mansard", 0.0)
    for i in range(6):
        F.dormer(b + (c - b) * (i + 0.5) / 6, 0.42, zm + 0.3, 1.25, 1.5, "#2b2d30", "#1f2124", depth=1.0)
    if not k.FAR:
        for i in range(int((c - b) / 0.45)):
            x = b + 0.2 + i * 0.45
            F.beam("#1b1d1f", (x, 0.38, zm + 0.05), (x, 1.05, zm + 2.1), 0.03)
    # east: two storeys of glass, six lights wide, in a grey frame under a cream fascia and low slates
    e0, e1 = c + 0.1, W - 0.05
    F.box("sb_red", c, c + 0.35, -1.0, 6.6, 0.06, 0, "FLR", always=True)
    F.rect(GR, c, W, -2.0, 0.12, -0.02)
    e0 += 0.35
    for z0, z1 in ((0.12, 2.95), (3.25, 5.6)):
        F.rect(("rc_inside", "#23424a"), e0, e1, z0, z1, 0.02)
    F.box(GR, e0, e1, 2.95, 3.25, 0.12, 0, always=True)
    for i in range(7):
        x = e0 + (e1 - e0) * i / 6
        F.box(GR, x - 0.045, x + 0.045, 3.25, 5.6, 0.1, 0, "FLR", always=i in (0, 6))
        if i in (0, 2, 4, 6):
            F.box(GR, x - 0.05, x + 0.05, 0, 2.95, 0.1, 0, "FLR", always=i in (0, 6))
    F.box("#e4dfcc", c + 0.2, W + 0.05, 5.6, 6.6, 0.22, 0.3, "FKLRT", always=True)
    F.box("#e4dfcc", c + 0.1, W + 0.15, 6.6, 6.75, 0.4, 0.3, "FKLRTB", always=True)
    k.roof("sb_slate", "sb_buff", B.quad(c + 0.2, W, -0.2, 9.0), B.y + 6.7, 1.5, "x", 0.05)
    for i in range(3):
        x = c + 1.6 + i * 2.1
        F.f("#16181a", [(x, 1.6, 7.32), (x + 0.9, 1.6, 7.32), (x + 0.9, 2.9, 7.72), (x, 2.9, 7.72)])
    k.body("sb_buff", B.ring, B.y - 2, B.y + 5.5, B.skip)
    k.face("sb_flat", [k.wpt(*p, B.y + 5.4) for p in k._ccw(list(B.ring))])
    solid(B.ring, B.y - 2, B.y + 10)
    q = B.quad(0, b, 0.02, 11)
    k.body("sb_orange", q, B.y, B.y + big, [(q[0], q[1])])
    k.face("sb_flat", [k.wpt(*p, B.y + big - 0.1) for p in q])
    q = B.quad(b, c, 0.02, 11)
    k.body("sb_red", q, B.y, B.y + 7.6, [(q[0], q[1])])
    q = B.quad(c + 0.1, W, 0.02, 9)
    k.body("sb_buff", q, B.y, B.y + 6.7, [(q[0], q[1])])
    B.done()
    # the yard gate: pale steel palisade
    palisade((-1421.5, 533.4), (-1410.8, 541.4), 5.2)


def palisade(p, q, y, h=2.4, c="#83898a"):
    F = Frame(p, q, (p[0] + (q[1] - p[1]), p[1] - (q[0] - p[0])), y)
    col((*p, y - 0.5), (*q, y - 0.5), (*q, y + h), (*p, y + h))
    n = max(2, int(F.W / (0.16 if not k.FAR else 0.45)))
    for i in range(n + 1):
        x = F.W * i / n
        w = 0.035
        F.f(c, [(x - w, -0.03, 0.08), (x + w, -0.03, 0.08), (x + w, -0.03, h - 0.12), (x, -0.03, h), (x - w, -0.03, h - 0.12)])
        F.f(c, [(x + w, 0.0, 0.08), (x - w, 0.0, 0.08), (x - w, 0.0, h - 0.12), (x, 0.0, h), (x + w, 0.0, h - 0.12)])
    for z in (0.45, h - 0.55):
        F.box(c, 0, F.W, z, z + 0.07, -0.0, 0.05, "FKTB", always=True)
    for i in range(int(F.W / 2.7) + 1):
        F.box(c, min(i * 2.7, F.W - 0.08), min(i * 2.7, F.W - 0.08) + 0.08, 0, h, -0.02, 0.12, "FKLRT", always=True)


def g_modern():
    # 142: corner flats over a food shop: glazed grey-green corner, white strip, red brick strip
    B = Bld(142, 3, 4)
    F, W = B.F, B.W
    F.shopfront(0, W, 3.4, "#2358ad", "#1f49b4", [("w", 5.0), ("d", 1.5)], "FOOD STORE", "#f0eee6", fh=0.6, mull=5, lights=0, riser=0.6, trim="#3a6fc4", goods=["#cfd3d2", "#c4c9c8"], back="#cfd3d2")
    F.box("sb_orange", 0.1, W * 0.68, -0.6, 0.5, 0.08, 0, "FT")
    F.rect("sb_orange", 0, W, 3.38, 3.5)
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + 3.5)
    c0, c1 = W * 0.36, W * 0.58
    g.rect("#76817f", 0, c0, 0, 8.55)
    for f in range(3):
        for j in range(3):
            x0, x1 = 0.12 + j * (c0 - 0.2) / 3, 0.04 + (j + 1) * (c0 - 0.2) / 3
            g.box("#4a5254", x0 - 0.03, x1 + 0.03, f * 2.85 + 0.75, f * 2.85 + 2.45, 0.02, 0, "F")
            g.rect(("rc_glass", "#ffb060" if (f + j) % 3 == 1 else "#000000"), x0 + 0.03, x1 - 0.03, f * 2.85 + 0.82, f * 2.85 + 2.38, -0.035)
        g.box("#5f6a69", 0, c0, f * 2.85 + 2.6, f * 2.85 + 2.8, 0.05, 0, "FTB")
    g.rect("sb_white", c0, c1, 0, 8.55)
    grid(g, "sb_orange", 0, 3, 2.85, 1, 2.0, 1.75, 0.7, "#d6d8d6", x0=c1, x1=W, bars=2)
    k.REAR = None
    fl = Frame(B.ring[4], (-1405.5, 536.9), B.inside, B.y)
    B.skip += [(B.ring[4], B.ring[5]), (B.ring[5], B.ring[6 % len(B.ring)])]
    fl.rect("#1f49b4", 0, fl.W, -1, 3.5)
    if B.F.loc(gp(fl, 0, 0))[1] > B.F.loc(gp(fl, fl.W, 0))[1]:
        w0, w1, r0, r1 = fl.W * 0.45, fl.W, 0.0, fl.W * 0.45
    else:
        w0, w1, r0, r1 = 0.0, fl.W * 0.55, fl.W * 0.55, fl.W
    grid(fl, "sb_greyren", 3.5, 3, 2.85, 1, 1.5, 1.7, 0.6, x0=w0, x1=w1)
    grid(fl, "sb_orange", 3.5, 3, 2.85, 1, 1.2, 1.5, 0.85, x0=r0, x1=r1)
    for f in range(3):
        balcony(fl, (w0 + w1) / 2, 3.5 + f * 2.85 + 0.25, 2.2, "#8f9b9e", 0.7)
    B.body("sb_orange", 12.05)
    F.box("sb_kerb", -0.05, W + 0.05, 12.05, 12.25, 0.1, 0.4, "FKLRT", always=True)
    q = B.quad(1.2, W - 0.6, 1.4, B.D - 1)
    allround(q, "sb_greyren", B.y + 12.05, 1, 2.5, 3.0, 1.6, 1.5, para=0.15)
    B.done()
    # 143 behind, and 141: the showpiece Victorian front
    q = [(-1405.5, 536.9), (-1403.4, 534.1), (-1396.1, 539.4), (-1398.1, 542.1)]
    k.body("sb_brown", q, 3.0, 17.0)
    k.face("sb_flat", [k.wpt(*p, 17.0) for p in k._ccw(q)])
    solid(q, 3.0, 17.0)
    B = Bld(141, 1, 2)
    F, W = B.F, B.W
    ms = W * 0.4
    shop(F, 0.35, ms - 0.12, 3.5, 3.5, "sb_orange", "#1b1c1f", "#1b1c1f", [("w", 0.9), ("d", 1.0), ("w", 0.9)], "GALLERY", "#dcd8cc", lights=0, mull=0)
    shop(F, ms + 0.12, W - 0.35, 3.5, 3.5, "sb_orange", "#5a5f61", "#3a3d42", [("w", 3.0), ("d", 1.0)], "STUDIO", "#dcd8cc", lights=1, mull=2, dcol="#6d7678")
    for x in (0.0, ms - 0.17, W - 0.35):
        F.box("#5f5a52", x, x + 0.35, -0.5, 3.6, 0.2, 0, "FLR", always=True)
    F.box("sb_stone", 0, W, 3.45, 3.8, 0.24, 0, always=True)
    z = 3.8
    F.rect("sb_orange", 0, W, z, z + 3.3)
    for x in (0.25, 0.75):       # square oriel bays
        x0, x1 = W * x - 1.5, W * x + 1.5
        F.box("#4a4e53", x0, x1, z + 0.25, z + 3.0, 0.7, 0, always=True)
        F.box("sb_stone", x0 - 0.1, x1 + 0.1, z + 3.0, z + 3.25, 0.85, 0, always=True)
        for m in range(3):
            F.rect(("rc_glass", "#ffb060" if m == 1 else "#000000"), x0 + 0.12 + m * 0.95, x0 + 0.98 + m * 0.95, z + 0.85, z + 2.75, -0.72)
    z += 3.3
    T = {"head": "sb_stone", "hh": 0.35, "splay": 0.0, "hout": 0.06, "nx": 0, "nz": 1, "sill": "#ddd0ae"}
    ops = [Op(W * x, 1.05, z + 0.6, 1.8) for x in (0.14, 0.36, 0.64, 0.86)]
    F.wall("sb_orange", 0, W, z, z + 3.1, ops)
    for o in ops:
        F.sash(o, "#e6e3d8", 0, 1, "#ddd0ae")
        head(F, o, "sb_stone", 0.35, 0.0, 0.06)
    for zz in (0.25, 1.0, 1.75, 2.75):
        F.box("sb_stone", 0, W, z + zz, z + zz + 0.16, 0.03, 0, "FT")
        F.box("sb_stone", 0, W, z - 3.3 + zz, z - 3.3 + zz + 0.16, 0.03, 0, "FT")
    z += 3.1
    F.cornice("sb_stone", 0, W, z, [(0.12, 0.15), (0.32, 0.18)])
    z += 0.33
    # a pointed brick gable striped with stone, stepping once, with a small pediment on top
    m = W / 2
    F.box("sb_orange", 0, W, z, z + 0.9, 0.03, 0.45, "FKLR", always=True)
    F.box("sb_stone", -0.06, W + 0.06, z + 0.9, z + 1.02, 0.12, 0.5, "FKLRTB", always=True)
    a0, a1, zt = W * 0.13, W * 0.87, z + 3.7
    g0, g1 = m - 1.15, m + 1.15
    poly = [(a0, z + 1.0), (a1, z + 1.0), (g1, zt), (g0, zt)]
    F.f("sb_orange", [(x, -0.03, zz) for x, zz in poly])
    F.f("sb_orange", [(x, 0.45, zz) for x, zz in poly[::-1]])
    for p, q in ((poly[3], poly[0]), (poly[1], poly[2])):         # stone-capped slopes
        F.f("sb_stone", [(p[0], -0.14, p[1] + 0.12), (p[0], 0.5, p[1] + 0.12), (q[0], 0.5, q[1] + 0.12), (q[0], -0.14, q[1] + 0.12)])
        F.f("sb_stone", [(p[0], -0.14, p[1] - 0.06), (q[0], -0.14, q[1] - 0.06), (q[0], -0.14, q[1] + 0.12), (p[0], -0.14, p[1] + 0.12)] if p[0] < q[0] and p[1] < q[1] else [(q[0], -0.14, q[1] - 0.06), (p[0], -0.14, p[1] - 0.06), (p[0], -0.14, p[1] + 0.12), (q[0], -0.14, q[1] + 0.12)][::-1])
    for i in range(4):
        zz = z + 1.35 + i * 0.62
        t_ = (zz - z - 1.0) / 2.7
        F.box("sb_stone", a0 + (g0 - a0) * t_, a1 + (g1 - a1) * t_, zz, zz + 0.14, 0.05, 0, "FT", always=True)
    F.box("sb_stone", g0 - 0.1, g1 + 0.1, zt, zt + 0.16, 0.16, 0.5, "FKLRTB", always=True)
    F.box("sb_orange", g0 + 0.15, g1 - 0.15, zt + 0.16, zt + 0.75, 0.03, 0.45, "FKLR", always=True)
    pediment(F, g0, g1, zt + 0.75, 0.75, 0.16, "sb_stone")
    F.f("sb_stone", [(g1, 0.45, zt + 0.75), (g0, 0.45, zt + 0.75), (m, 0.45, zt + 1.5)])
    for x in (0.42, 0.58):
        o = Op(W * x, 0.75, z + 1.75, 1.0, "round")
        F.pane(("rc_glass", "#ffb060" if x > 0.5 else "#000000"), o, -0.045)
        F.arch_band("sb_stone", o, 0.18, 0.09)
    F.cyl("sb_stone", m, 0.15, zt + 1.4, zt + 1.75, 0.16, 0.2, 8, always=True)
    F.cyl("sb_stone", m, 0.15, zt + 1.75, zt + 2.15, 0.2, 0.05, 8, always=True)
    for x in (0.2, W - 0.2):
        F.cyl("sb_stone", x, 0.2, z + 1.0, z + 2.2, 0.2, 0.03, 6)
        F.chimney("sb_orange", x + (0.4 if x < 1 else -0.4), 4, z, z + 4.4, 0.8, 1.6, 4)
    B.body("sb_orange", z, "sb_slate")
    B.done()
    # 140: modern flats, pale render over a drive-through, then brick with glass balconies
    B = Bld(140, 0, 2)
    B.skip = [(B.ring[0], B.ring[1]), (B.ring[1], B.ring[2])]
    F, W = B.F, B.W
    h = 2.85
    s = W * 0.45
    B.skip += [(B.ring[7], B.ring[8]), (B.ring[8], B.ring[9])]
    B.way(0.4, s - 0.35, 2.86, B.ring[7], B.ring[9], "sb_orange", "#b9b9b4", y=0.55, floor=(-0.01, -0.075))      # Lyon Court runs through here
    for x in (0.0, s - 0.35):
        F.box("sb_greyren", x, x + 0.4, -2.0, 3.0, 0.0, 0.6, "FLR", always=True)
    F.rect("sb_greyren", 0, s, 2.85, 3.0)
    F.f("sb_greyren", [(0, 0, 2.86), (s, 0, 2.86), (s, 0.6, 2.86), (0, 0.6, 2.86)][::-1])
    if k.FAR:
        F.rect("#26282b", 0.4, s - 0.3, 0, 2.86, 0.3)
    grid(F, "sb_greyren", 3.0, 3, h, 2, 1.15, 1.6, 0.75, x0=0, x1=s)
    r = W * 0.73
    F.rect("sb_orange", s, r, -2.0, 0.15)
    grid(F, "sb_orange", 0.15, 4, h, 1, 1.5, 1.6, 0.75, x0=s, x1=r)
    F.rect("sb_greyren", r, W, -2.0, 0.15)
    grid(F, "sb_greyren", 0.15, 4, h, 1, 1.5, 2.05, 0.15, x0=r, x1=W)
    for f in range(1, 4):              # balconies fronted with pale glass
        zf, cx = 0.15 + f * h, (r + W) / 2
        F.box("#a9adaa", cx - 1.15, cx + 1.15, zf - 0.1, zf + 0.06, 0.75, 0, "FLRTB", always=True)
        F.box("#a7b4b6", cx - 1.12, cx + 1.12, zf + 0.12, zf + 1.05, 0.73, -0.69, "FKLRT", always=True)
        F.box("#8f9b9e", cx - 1.15, cx + 1.15, zf + 1.05, zf + 1.1, 0.75, 0, "FLRT")
    top = 0.15 + 4 * h
    F.rect("sb_greyren", 0, s, 3.0 + 3 * h, top)
    F.box("sb_kerb", 0, W, top, top + 0.2, 0.1, 0.3, "FKLRT", always=True)
    B.body("sb_orange", top)
    q = B.quad(1.2, W - 1.0, 1.6, B.D - 1.5)
    allround(q, "#6d7277", B.y + top, 1, 2.6, 3.0, 1.6, 1.5, para=0.15)
    B.done()
    # 189: yellow brick terrace-like flats with a grey mansard
    B = Bld(189, 0, 1)
    F, W = B.F, B.W
    F.rect("sb_white", 0, W, -2.0, 0.05)
    fr = [(i + 0.5) / 6 for i in range(6)]
    ops = [Op(W * c, 1.1, 0.95, 1.45) for i, c in enumerate(fr) if i not in (3, 5)]
    d1, d2 = Op(W * fr[3], 1.1, 0.06, 2.35), Op(W * fr[5], 1.5, 0.06, 2.5)
    F.wall("sb_white", 0, W, 0.05, 2.95, ops + [d1, d2], t=0.12)
    if not k.FAR:
        for o in ops:
            F.rect(("rc_glass", "#ffb060" if k.rng.random() < 0.35 else "#000000"), o.x0, o.x1, o.z0, o.z1, 0.12)
            F.frame(o, "#3d4246", 0.12, 0.06, 0.04)
            F.bars(o, "#3d4246", 0.12, 1, 0, 0.05)
            F.box("sb_kerb", o.x0 - 0.1, o.x1 + 0.1, o.z0 - 0.1, o.z0, 0.08, 0)
    F.door(d1, "#4a617a", 0.12, glazed=0.4)
    F.railing(d1.x0 - 0.12, d1.x1 + 0.12, 0.1, 1.0, 0.22, "#3d5168", floor=False)
    F.rect("#1c1e20", d2.x0, d2.x1, d2.z0, d2.z1, 0.12)
    grid(F, "sb_yellow", 2.95, 2, 2.8, 6, 1.05, 1.5, 0.8, "#33383c", heads="#d8cfb8")
    z = 8.55
    for i in range(1, 3):
        for d in (-0.11, 0.11):
            F.pipe(W * i / 3 + d, 0, z, "#5a4334")
    F.box("sb_kerb", 0, W, z - 0.1, z + 0.12, 0.18, 0, always=True)
    B.body("sb_brown", z)
    B.roof("#5d6166", None, z, 3.1, "mansard", 0.0)
    for i in range(3):
        F.dormer(W * (i + 0.5) / 3, 0.35, z + 0.4, 3.4, 1.6, "#5d6166", "#4a4d51", depth=1.5)
    B.done()


def white_lintel(i, a, b, ground="sb_dkbrown", dx=0.26, door_col="#2a3442", para=0.75):
    """The Victorian row: three storeys over a basement, wedge lintels, round-arched doors up steps."""
    B = Bld(i, a, b)
    F, W = B.F, B.W
    L = {"head": WHITE, "hh": 0.33, "splay": 0.14, "hout": 0.05, "nz": 1, "nx": 0, "sill": WHITE}
    b0 = 0.95
    F.wall(ground, 0, W, -2.0, b0, [Op(W * (1 - dx), 1.1, 0.1, 0.65)], t=0.2)
    F.rect(("rc_glass", "#000000"), W * (1 - dx) - 0.55, W * (1 - dx) + 0.55, 0.1, 0.75, 0.2)
    f = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + b0)
    o = Op(W * dx, 1.0, 0.03, 2.1, "round")
    z = fronts(f, ground, [(3.1, [("o", o), ("s", 1 - dx, 1.15, 1.85, 0.7, L)])], None, base=0)
    g = Frame(gp(F, 0, 0), gp(F, W, 0), B.inside, B.y + b0 + 3.1)
    z = fronts(g, "sb_dkbrown", [(2.9, [("s", x, 1.05, 1.75, 0.6, L) for x in (0.26, 0.74)]), (2.5, [("s", x, 1.0, 1.45, 0.55, L) for x in (0.26, 0.74)])], None, base=0)
    f.door(o, door_col, 0.16, light=0.0)
    f.arch_band(WHITE, o, 0.24, 0.07)
    for zz in (3.05, 5.95):
        f.box(WHITE, 0, W, zz, zz + 0.16, 0.04, 0, "FT", always=True)
    g.cornice(WHITE, 0, W, z, [(0.12, 0.12), (0.3, 0.14)], ret=False)
    t = parapet(g, "sb_dkbrown", z + 0.26, para, WHITE) + b0 + 3.1
    n = 5
    for s in range(n):
        F.box("sb_cope", o.x0 - 0.15, o.x1 + 0.15, -0.4, b0 * (n - s) / n, 0.3 + 0.27 * s, 0 if s == 0 else -0.03 - 0.27 * s, "FLRT", always=s in (0, 2))
    if not k.FAR:
        for x in (o.x0 - 0.12, o.x1 + 0.12):
            F.beam(IRON, (x, -0.1, b0 + 0.95), (x, -1.45, 1.0), 0.035)
            F.beam(IRON, (x, -1.45, 0), (x, -1.45, 1.0), 0.035)
        x0, x1 = (o.x1 + 0.2, W) if dx < 0.5 else (0, o.x0 - 0.2)
        F.railing(x0, x1, 0.0, 1.05, 1.2, IRON, 0.14, floor=False)
    B.body("sb_dark", t, drop=0.6)
    F.chimney("sb_dark", W - 0.4, B.D * 0.35, t - 0.8, t + 1.8, 0.7, 1.8, 4)
    B.done()


def g_white_lintels():
    white_lintel(188, 4, 0, "sb_white", 0.74, "#22262b")
    white_lintel(187, 0, 1, "sb_dkbrown", 0.26, "#7a2a28")
    white_lintel(186, 0, 1, "sb_dkbrown", 0.26, "#24433a")
    white_lintel(185, 0, 1, "sb_white", 0.26, "#26324a")
    # 170: long yellow brick range with the carriage opening
    B = Bld(170, 0, 2)
    B.skip = [(B.ring[0], B.ring[1]), (B.ring[1], B.ring[2])]
    F, W = B.F, B.W
    n = 9
    L = {"head": WHITE, "hh": 0.3, "splay": 0.0, "hout": 0.03, "nz": 1, "nx": 0, "sill": WHITE}
    cs = [(i + 0.5) / n for i in range(n)]
    way = 4                    # the fifth bay: Bourne Court runs through here on the map
    ga = Op(W * cs[way], 2.9, 0.0, 3.0)
    it = [("o", ga)]
    for i, c in enumerate(cs):
        if i == way:
            continue
        it.append(("d", c, 0.95, 2.15, "#e4e2da", {"style": "", "light": 0.35}) if i in (1, 5, 8) else ("s", c, 1.05, 1.75, 0.8, L))
    z = fronts(F, "sb_buff", [(3.3, it), (3.0, [("s", c, 1.05, 1.75, 0.65, L) for i, c in enumerate(cs) if i != way]), (2.7, [("s", c, 1.05, 1.5, 0.6, L) for c in cs])], None)
    B.skip += [(B.ring[9], B.ring[10]), (B.ring[10], B.ring[11])]
    B.way(ga.x0, ga.x1, 3.0, B.ring[9], B.ring[11], "sb_yellow", "#2a2622", y=0.16)
    bay(F, W * cs[way], 2.0, 3.7, 6.1, 0.6, WHITE, 0.55)
    for zz in (3.25, 6.25):
        F.box("#d9d0b6", 0, W, zz, zz + 0.14, 0.03, 0, "FT", always=True)
    t = parapet(F, "sb_buff", z, 0.8)
    B.body("sb_buff", t, drop=0.6)
    for x in (0.4, W * 0.28, W * 0.5, W * 0.72, W - 0.4):
        F.chimney("sb_buff", x, 4.5, t - 0.8, t + 1.9, 0.8, 1.8, 5)
    for x0, x1 in ((0.2, W * cs[way] - 1.8), (W * cs[way] + 1.8, W - 0.2)):
        F.box("sb_hedge", x0 + 0.3, x1 - 0.3, 0, 0.75, 0.75, -0.25, "FLRT", always=True)
        F.railing(x0, x1, 0.0, 1.05, 1.1, IRON, 0.15, floor=False)
    B.done()
    # 169 and 168: one dark yellow front, a brown door between them
    for i, a, b, hd, dc in ((169, 0, 1, WHITE, None), (168, 0, 1, "#c2ad82", "#5a4030")):
        B = Bld(i, a, b)
        F, W = B.F, B.W
        L = {"head": hd, "hh": 0.3, "splay": 0.12 if i == 169 else 0.0, "hout": 0.03, "nz": 1, "nx": 0 if i == 169 else 1, "sill": WHITE}
        it = [("s", x, 1.05, 1.75, 0.8, L) for x in ((0.27, 0.74) if dc is None else (0.7,))]
        if dc:
            it.append(("d", 0.18, 0.95, 2.1, dc, {"style": "", "light": 0.35}))
        z = fronts(F, "sb_yellow", [(3.3, it), (3.0, [("s", x, 1.05, 1.7, 0.65, L) for x in (0.27, 0.74)]), (2.6, [("s", x, 1.05, 1.45, 0.55, L) for x in (0.27, 0.74)])], None)
        F.box(WHITE, 0, W, 3.25, 3.4, 0.04, 0, "FT", always=True)
        t = parapet(F, "sb_yellow", z, 0.8)
        B.body("sb_yellow", t, drop=0.6)
        F.chimney("sb_yellow", W - 0.4, 4, t - 0.8, t + 1.7, 0.7, 1.7, 4)
        F.box("sb_yellow", 0, W - 1.0, -0.3, 0.85, 1.35, -1.13, "FKLRT", always=True)
        F.box("sb_cope", 0, W - 1.0, 0.85, 0.92, 1.4, -1.08, "FKLRT")
        F.railing(W - 1.0, W - 0.05, 0.0, 0.95, 1.3, IRON, 0.13, floor=False)
        B.done()


def g_new_flats():
    # not on the map: yellow brick wings, white middle, raised on a white ground floor, black balconies
    ring = [(-1331.6, 608.7), (-1308.1, 627.7), (-1301.8, 619.9), (-1325.3, 600.9)]
    B = Bld("new flats", 0, 1, y0=5.65, ring=ring)
    F, W = B.F, B.W
    # upper floors overhang a white ground floor set 1.2 m back; a thin column carries the river end
    B.skip = [(ring[0], ring[1])]
    sb = 1.2
    g0 = [Op(W * x, 3.0, 0, 2.7) for x in (0.4, 0.94)]
    gw = [Op(W * x, w_, 0.95, 1.35) for x, w_ in ((0.05, 1.6), (0.15, 0.7), (0.28, 1.6), (0.5, 0.7), (0.565, 1.6), (0.69, 0.7), (0.84, 1.6))]
    gd = [Op(W * x, 0.95, 0.75, 2.05) for x in (0.21, 0.455, 0.625)]
    F.wall("sb_white", 0, W, -2.0, 2.95, g0[:1] + gw + gd, y=sb, t=0.14)
    recess(F, g0[0], 9.0, "sb_white", y=sb)
    for o in gw:
        if not k.FAR:
            F.rect(("rc_glass", "#ffb060" if k.rng.random() < 0.4 else "#000000"), o.x0, o.x1, o.z0, o.z1, sb + 0.14)
            F.frame(o, "#2f3438", sb + 0.14, 0.07, 0.05)
            F.bars(o, "#2f3438", sb + 0.14, 1 if o.w > 1 else 0, 0, 0.05)
    for o in gd:
        F.door(o, "#2f3438", sb + 0.14, glazed=0.55)
        F.box("#e8d8b0", o.x1 + 0.25, o.x1 + 0.37, 2.2, 2.4, -(sb - 0.1), sb, "FLRTB")
        for s in range(4):
            F.box("#232527", o.x0 - 0.1, o.x1 + 0.1, 0.55 - 0.17 * s, 0.65 - 0.17 * s, -(sb - 0.9 - 0.27 * s) + 0.27, sb - 0.9 - 0.27 * s + 0.02, "FLRTB")
        F.box("#232527", o.x0 - 0.1, o.x1 + 0.1, 0.62, 0.74, -(sb - 0.9), sb, "FLRTB")
        for sg in (o.x0 - 0.1, o.x1 + 0.1):
            F.beam("#232527", (sg, sb - 0.9, 1.7), (sg, sb - 1.9, 1.0), 0.035)
            F.beam("#232527", (sg, sb, 1.7), (sg, sb - 0.9, 1.7), 0.035)
    F.f("sb_white", [(0, sb + 0.1, 2.94), (W, sb + 0.1, 2.94), (W, 0, 2.94), (0, 0, 2.94)])       # the soffit
    F.box("sb_white", 0, W, 2.94, 3.12, 0.02, 0, "F", always=True)
    F.cyl("sb_white", W - 0.25, 0.25, -0.5, 2.95, 0.13, n=10, always=True)
    top = 2.95 + 2 * 2.8
    for a, b, kind in ((0.0, 0.33, "wing"), (0.33, 0.62, "white"), (0.62, 1.0, "wing")):
        x0, x1 = W * a, W * b
        L = x1 - x0
        for f in range(2):
            z0 = 2.95 + f * 2.8
            if kind == "white":
                ws = [Op(x0 + L * c, 1.75, z0 + 0.75, 1.55) for c in (0.27, 0.74)]
            else:
                ws = [Op(x0 + L * c, w_, z0 + s0, h_) for c, w_, s0, h_ in ((0.2, 1.55, 0.2, 2.1), (0.54, 0.85, 0.55, 1.75), (0.85, 1.55, 0.2, 2.1))]
            F.wall("sb_white" if kind == "white" else "sb_yellow", x0, x1, z0, z0 + 2.8, ws, t=0.13)
            for j, o in enumerate(ws):
                if not k.FAR:
                    F.rect(("rc_glass", "#ffb060" if k.rng.random() < 0.35 else "#000000"), o.x0, o.x1, o.z0, o.z1, 0.13)
                    F.frame(o, "#2a333d", 0.13, 0.07, 0.05)
                    F.bars(o, "#2a333d", 0.13, 1 if o.w > 1 else 0, 0, 0.07)
                if kind == "white":
                    F.box("#6d5138", o.x0 - 0.05, o.x1 + 0.05, o.z1, o.z1 + 0.22, 0.015, 0, "F", always=True)
                else:
                    F.box("sb_white", o.x0 - 0.02, o.x1 + 0.02, o.z1, z0 + 2.8 + (0.2 if f == 0 else 0), 0.02, 0, "F", always=True)
                    if j != 1:
                        F.railing(o.x0 - 0.15, o.x1 + 0.15, o.z0 - 0.05, 1.05, 0.3, "#23272b", 0.13)
    F.box("#4a4d51", -0.1, W + 0.1, top, top + 0.15, 0.2, 0, always=True)
    lowr = B.quad(0, W, sb, B.D)
    k.body("sb_white", lowr, B.y - 2, B.y + 2.95, [(lowr[0], lowr[1])])
    k.body("sb_yellow", ring, B.y + 2.95, B.y + top, B.skip)
    k.face("sb_flat", [k.wpt(*p, B.y + top) for p in k._ccw(ring)])
    solid(lowr, B.y - 2, B.y + 2.95)
    solid(ring, B.y + 2.95, B.y + top)
    q = B.quad(1.0, W - 1.0, 1.5, B.D - 1.0)
    allround(q, "#c9cccb", B.y + top, 1, 2.5, 3.0, 1.8, 1.5, para=0.0)
    r = B.quad(0.2, W - 0.2, 0.7, B.D - 0.2)
    k.face("#3f4246", [k.wpt(*p, B.y + top + 2.72) for p in r])
    k.face("#3f4246", [k.wpt(*p, B.y + top + 2.6) for p in r[::-1]])
    for i in range(4):
        p, s = r[i], r[(i + 1) % 4]
        k.face("#3f4246", [k.wpt(*p, B.y + top + 2.6), k.wpt(*s, B.y + top + 2.6), k.wpt(*s, B.y + top + 2.72), k.wpt(*p, B.y + top + 2.72)])
    # spear-topped railing at the edge of the forecourt
    for x0, x1 in ((W * 0.18, W * 0.44), (W * 0.62, W - 0.3)):
        F.railing(x0, x1, 0.0, 1.2, 2.05, "#3c4043", 0.15, floor=False)
    B.done()


def g_optical():
    """The old optical works: brown-yellow brick, red arches, painted black bands, and the gabled hall."""
    R = OUT[159]
    t0 = k.tris()
    y = 5.85
    inn = (-1293.0, 622.0)
    k.REAR = None
    # west block, three storeys: drive-through under a black beam, paired windows, and the stair windows stacked over the
    # front door at the joint with the low block
    RA, KS = "#9a4430", "#d8d2c0"

    def flat_arch(F, o, h=0.3):
        if k.FAR:
            return
        head(F, o, RA, h, 0.1, 0.015)
        F.f(KS, [(o.cx - 0.09, -0.04, o.z1), (o.cx + 0.09, -0.04, o.z1), (o.cx + 0.13, -0.04, o.z1 + h + 0.05), (o.cx - 0.13, -0.04, o.z1 + h + 0.05)])
        F.box("#8f8a7c", o.x0 - 0.12, o.x1 + 0.12, o.z0 - 0.12, o.z0, 0.09, 0)

    F = Frame(R[4], R[3], inn, y)
    W = F.W
    ga = Op(W * 0.24, 3.7, 0.0, 3.45)
    lowo = Op(W * 0.63, 1.7, 1.75, 0.65, "seg", 0.18)
    fd = Op(W * 0.895, 1.0, 0.12, 2.1)
    st1, st2 = Op(W * 0.895, 1.0, 3.35, 1.45), Op(W * 0.895, 1.0, 6.75, 2.35)
    z = 10.2
    up1 = [Op(W * x, 1.0, 4.55, 1.75) for x in (0.12, 0.3, 0.55, 0.73)]
    up2 = [Op(W * x, 1.0, 7.75, 1.7) for x in (0.12, 0.3, 0.55, 0.73)]
    F.wall("sb_yellow", 0, W, -2.0, z, [ga, lowo, fd, st1, st2] + up1 + up2, t=0.2)
    for o in [st1, st2] + up1 + up2:
        F.sash(o, "#e2dfd6", 1, 3 if o.h < 2 else 5, None, t=0.2)
        flat_arch(F, o)
    F.sash(lowo, "#e2dfd6", 2, 0, "#8f8a7c", t=0.2)
    F.arch_band(RA, lowo, 0.26, 0.015, foot=False)
    # the front door: black, between white side lights, under a broad red arch
    F.door(fd, "#17181a", 0.14, light=0.35)
    if not k.FAR:
        for x0, x1 in ((fd.x0 - 0.24, fd.x0), (fd.x1, fd.x1 + 0.24)):
            F.box("#e6e3d8", x0, x1, 0.12, 2.3, 0.05, 0, "FLRT")
            F.rect(("rc_glass", "#ffb060"), x0 + 0.05, x1 - 0.05, 0.95, 2.15, -0.06)
        ab = Op(W * 0.895, 1.5, 0.12, 2.2, "seg", 0.28)
        F.arch_band(RA, ab, 0.34, 0.03, foot=False)
        F.f("#e6e3d8", [(ab.x0, -0.02, 2.3), (ab.x1, -0.02, 2.3)] + [(x, -0.02, zz) for x, zz in ab.curve()])
        F.box("sb_cope", fd.x0 - 0.35, fd.x1 + 0.35, -0.3, 0.12, 0.35, 0.1, "FLRT")
    # the way through to Leech Court is open
    for x, a, b in ((ga.x0, 0.2, 8.8), (ga.x1, 8.8, 0.2)):
        F.f("sb_yellow", [(x, a, -0.6), (x, b, -0.6), (x, b, 3.45), (x, a, 3.45)])
    F.f("#3a322b", [(ga.x0, 0.2, 3.44), (ga.x0, 8.8, 3.44), (ga.x1, 8.8, 3.44), (ga.x1, 0.2, 3.44)])
    F.box("#1b1c1e", ga.x0 - 0.35, ga.x1 + 0.35, 3.4, 3.72, 0.12, 0, "FLRTB", always=True)
    F.box("#1a1a1b", 0.05, W * 0.8, 6.75, 7.3, 0.02, 0, "F", always=True)
    F.text("PRECISION WORKSHOPS", W * 0.42, 7.02, 0.03, 0.4, "#e6e2d6", W * 0.74)
    for zz in (3.9, 4.35):
        F.box(RA, 0, W * 0.82, zz, zz + 0.05, 0.012, 0, "F")
    F.pipe(W * 0.47, 0, z, "#2a2b2d")
    F.pipe(W * 0.8, 0, z - 0.1, "#2a2b2d")
    F.box("#4a4640", -0.1, W + 0.1, z, z + 0.2, 0.4, 0, always=True)
    A = [gp(F, 0, 0), gp(F, W, 0), gp(F, W, 9), gp(F, 0, 9)]
    k.body("sb_yellow", A, y - 2, y + z, [(A[0], A[1]), (A[2], A[3])], {(A[3], A[0]): "#1f2022"})       # the west flank is painted black
    k.roof("sb_slate", "sb_yellow", A, y + z + 0.1, 2.3, "x", 0.2)
    k.REAR = None
    G = Frame(A[2], A[3], gp(F, W / 2, 4), y)
    G.wall("sb_yellow", 0, W, -0.6, z, [Op(W - ga.cx, 3.7, 0.0, 3.45)], t=0.2)
    for x0, x1 in ((0, ga.x0), (ga.x1, W)):
        solid([gp(F, x0, 0), gp(F, x1, 0), gp(F, x1, 9), gp(F, x0, 9)], y - 1, y + z)
    for d in (0, 9):
        col((*gp(F, ga.x0, d), y + 3.4), (*gp(F, ga.x1, d), y + 3.4), (*gp(F, ga.x1, d), y + z), (*gp(F, ga.x0, d), y + z))
    k.REAR = None
    # east block, two storeys: four windows above, five below, two painted bands
    F = Frame(R[3], R[2], inn, y)
    W = F.W
    z = 7.3
    lo5 = [Op(W * c, w_, 1.05, 1.95) for c, w_ in ((0.05, 0.85), (0.2, 1.2), (0.37, 1.2), (0.69, 1.2), (0.875, 1.2))]
    up4 = [Op(W * c, 1.1, 5.0, 1.45) for c in (0.21, 0.37, 0.66, 0.84)]
    F.wall("sb_yellow", 0, W, -0.6, z, lo5 + up4, t=0.2)
    for o in lo5 + up4:
        F.sash(o, "#e2dfd6", 1, 3, None, t=0.2)
        flat_arch(F, o)
    F.box("#1a1a1b", 0.0, W - 0.1, 3.85, 4.6, 0.02, 0, "F", always=True)
    F.text("OPTICAL & SCIENTIFIC INSTRUMENTS", W / 2, 4.22, 0.03, 0.46, "#e6e2d6", W - 1.6)
    J = Frame(R[4], R[3], inn, y)          # one board across the joint, in the taller block's plane
    J.box("#1a1a1b", J.W - 1.95, J.W + W * 0.155, 5.35, 5.95, 0.22, 0.3, "FLRTB", always=True)
    J.text("MANUFACTURERS", J.W + (W * 0.155 - 1.95) / 2, 5.65, 0.235, 0.36, "#e6e2d6", 3.7)
    F.box("#1a1a1b", W * 0.425, W * 0.605, 5.35, 5.95, 0.02, 0, "F", always=True)
    F.text("OF", W * 0.515, 5.65, 0.03, 0.36, "#e6e2d6", 1.5)
    for zz in (0.55, 3.6, 4.85, 6.75):
        F.box(RA, 0, W, zz, zz + 0.05, 0.012, 0, "F")
    F.pipe(W - 0.15, 0, z, "#2a2b2d")
    F.box("#4a4640", -0.05, W + 0.1, z, z + 0.18, 0.3, 0, always=True)
    F.chimney("sb_brown", W * 0.5, 5.0, z + 1.0, z + 3.0, 1.0, 0.7, 3)
    A = [gp(F, 0, 0), gp(F, W, 0), gp(F, W, 8.5), gp(F, 0, 8.5)]
    k.body("sb_yellow", A, y - 2, y + z, [(A[0], A[1])])
    k.roof("sb_slate", "sb_yellow", A, y + z + 0.1, 2.0, "x", 0.2)
    solid(A, y - 1, y + z)
    k.REAR = None
    # the hall, end-on to the street behind a yard wall: round window over three tall gridded ones
    E, X = (-1277.3, 639.4), (-1283.7, 634.6)
    F = Frame(X, E, (-1276.0, 631.0), y)
    W = F.W
    r = [Op(W * x, 1.35, 4.0, 1.75, "seg", 0.15) for x in (0.2, 0.5, 0.8)]
    F.wall("sb_yellow", 0, W, -0.6, 3.5, [], t=0.15)
    F.wall("sb_yellow", 0, W, 3.5, 6.9, r, t=0.15)
    for o in r:
        F.sash(o, "#8ea0ab", 3, 3, "#8f8a7c", t=0.15)
        F.arch_band("#9a4430", o, 0.24, 0.015, foot=False)
    F.box("#9a4430", 0, W, 3.35, 3.6, 0.012, 0, "F", always=True)
    A = [gp(F, 0, 0), gp(F, W, 0), gp(F, W, 14.5), gp(F, 0, 14.5)]
    k.roof("sb_slate", "sb_yellow", A, y + 6.9, 2.9, "y", 0.2)
    F.disc("#9a4430", W / 2, 8.2, 0.68, 0.68, 0.03)
    F.disc(("rc_glass", "#ffb060"), W / 2, 8.2, 0.46, 0.46, 0.05)
    k.body("sb_yellow", A, y - 2, y + 6.9, [(A[0], A[1]), (A[1], A[2])])
    solid(A, y - 1, y + 6.9)
    G = Frame(A[1], A[2], (-1282, 628), y)
    n = max(2, int(G.W / 3.4))
    for z0, hh, zs, wh in ((-1.0, 4.3, 1.1, 1.75), (3.3, 3.6, 1.0, 1.6)):       # white framed windows under arches down the side
        r = [Op(G.W * (i + 0.5) / n, 1.35, z0 + (2.1 if z0 < 0 else zs), wh, "seg", 0.22) for i in range(n)]
        G.wall("sb_yellow", 0, G.W, z0, z0 + hh, r, t=0.16)
        for o in r:
            G.sash(o, "#ecebe4", 2, 3, "#8f8a7c", t=0.16)
            G.arch_band("#9a4430", o, 0.24, 0.015, foot=False)
    G.rect("sb_yellow", 0, G.W, -1.6, -1.0)
    k.REAR = None
    # low outhouse and the yard wall with its red courses
    L = Frame(R[2], R[1], inn, y)
    q = [gp(L, 0, 1.2), gp(L, 3.4, 1.2), gp(L, 3.4, 8.0), gp(L, 0, 8.0)]
    k.body("sb_yellow", q, y - 1, y + 2.7)
    k.roof("sb_slate", "sb_yellow", q, y + 2.7, 1.3, "y", 0.2)
    for a, b in ((R[2], R[0]), (R[0], E)):
        L = Frame(a, b, (-1284.0, 638.0), y)
        L.box("sb_yellow", 0, L.W, -1.0, 2.3, 0.0, 0.24, "FKLR", always=True)
        L.box("sb_cope", -0.05, L.W + 0.05, 2.3, 2.42, 0.05, 0.3, "FKLRTB", always=True)
        for zz in (0.7, 1.75):
            L.box("#9a4430", 0, L.W, zz, zz + 0.16, 0.012, 0, "F", always=True)
        col((*a, y - 1), (*b, y - 1), (*b, y + 2.4), (*a, y + 2.4))
    # the rear wing
    q = [(-1293.1, 608.4), (-1288.3, 607.1), (-1279.4, 618.2), (-1283.2, 623.0)]
    allround(q, "sb_yellow", y - 0.2, 2, 3.0, 3.2, 1.2, 1.4, "#dcd9cf")
    k.COUNT.append(["159", k.tris() - t0])


# ------------------------------------------------------------------ Bath Hard Lane: viaduct, arch, garden, square

LANE = [601.0, 6.2, 612.0, 6.0, 621.0, 5.5, 630.0, 5.1, 637.0, 5.1, 643.0, 5.2, 648.0, 5.3, 656.0, 5.5, 660.0, 5.85, 664.0, 6.1, 669.5, 6.2]


def filled_arch(F, cx, w, z0, spring, rise, fill, what=""):
    """An arch of the viaduct bricked up or rendered, with two rings of brick."""
    o = Op(cx, w, z0, spring, "seg" if rise < w / 2 - 0.01 else "round", rise)
    if k.FAR:
        F.rect(fill, o.x0, o.x1, o.z0, o.z1 + rise * 0.7, -0.03)
        return
    F.pane(fill, o, -0.03)
    F.arch_band("sb_wall_dk", o, 0.3, 0.09, foot=False)
    F.arch_band("sb_wall", o, 0.62, 0.05, foot=False)
    if what == "door":
        F.rect("#3f4a45", cx - 0.55, cx + 0.55, z0, z0 + 2.1, -0.06)
        F.rect(("rc_glass", "#ffb060"), cx + w * 0.22, cx + w * 0.22 + 0.9, z0 + 1.1, z0 + 2.0, -0.06)
    elif what == "window":
        F.rect("#d8d6cc", cx - 0.7, cx + 0.7, z0 + 1.2, z0 + 2.3, -0.05)
        F.rect(("rc_glass", "#000000"), cx - 0.6, cx + 0.6, z0 + 1.3, z0 + 2.2, -0.06)
    elif what:
        F.box("#2f5fa8", cx - 1.9, cx + 1.9, z0 + spring + rise - 1.35, z0 + spring + rise - 0.45, 0.1, 0, always=True)
        F.text(what, cx, z0 + spring + rise - 0.9, 0.11, 0.3, "#eef0f0", 3.5)


VTOP = 12.1         # top of the parapet
VDECK = 10.85       # the flat between the parapets, under the ballast


def viaduct_side(a, b, inside, y, arches, z1=VTOP, rail=True):
    F = Frame(a, b, inside, y)
    W, H = F.W, z1 - y
    F.rect("sb_viad", 0, W, -2.5, H)
    n = max(1, round(W / 6.5))
    for i in range(n + 1):
        x = min(max(W * i / n, 0.55), W - 0.55)
        F.box("sb_viad", x - 0.55, x + 0.55, -2.5, H - 0.75, 0.16, 0, "FLRT", always=True)
    for d, z, h in ((0.1, H - 0.75, 0.15), (0.2, H - 0.6, 0.15), (0.3, H - 0.45, 0.45)):
        F.box("sb_viad", 0, W, z, z + h, d, 0, "FTB", always=True)
    F.box("sb_wall_dk", -0.05, W + 0.05, H, H + 0.16, 0.36, 0.25, "FKLRTB", always=True)
    F.f("sb_viad", [(W, 0.24, H - 1.6), (0, 0.24, H - 1.6), (0, 0.24, H), (W, 0.24, H)])
    for x, w, sp, ri, fill, what in arches:
        filled_arch(F, W * x, w, 0.0, sp, ri, fill, what)
    if rail:
        m = max(1, round(W / 2))
        for i in range(m + 1):
            F.beam("#b4b9b8", (W * i / m, 0.1, H + 0.1), (W * i / m, 0.1, H + 1.2), 0.05)
        for z in (0.7, 1.18):
            F.beam("#b4b9b8", (0, 0.1, H + z), (W, 0.1, H + z), 0.045, always=True)
        for i in range(int(W / 1.3)):
            if k.rng.random() < 0.5:
                x = k.rng.uniform(0.3, W - 0.3)
                for _ in range(4):
                    F.blob(k.rng.choice(["#4a5e2e", "#5b6f38", "#3d5028"]), x + k.rng.uniform(-0.5, 0.5), k.rng.uniform(-0.3, 0.3), H + k.rng.uniform(-0.3, 0.7), k.rng.uniform(0.18, 0.42))
    col((*a, y - 2), (*b, y - 2), (*b, z1 + 1.1), (*a, z1 + 1.1))
    return F


def lane_arch():
    """The lane's vault, right through, washed blue after dark."""
    a0, a1 = (-1250.9, 651.6), (-1245.8, 658.7)          # street side: between the two parts
    b0, b1 = (-1242.7, 633.8), (-1239.3, 640.5)          # river side
    c = ((a0[0] + b1[0]) / 2, (a0[1] + b1[1]) / 2)
    y = 5.42
    Fs, Fr = Frame(a0, a1, c, y), Frame(b0, b1, c, 5.1)
    H = VTOP - y
    ops = []
    for F, yy in ((Fs, y), (Fr, 5.1)):
        o = Op(F.W / 2, 4.2, -0.4, 2.75, "seg", 1.45)
        ops.append(o)
        far, k.FAR = k.FAR, False
        F.wall("sb_viad", 0, F.W, -2.5, VTOP - yy, [o], t=0.35)
        k.FAR = far
        F.arch_band("sb_wall_dk", o, 0.36, 0.1, foot=False)
        F.arch_band("sb_viad", o, 0.7, 0.05, foot=False)
        for d, z, h in ((0.1, 0.75, 0.15), (0.2, 0.6, 0.15), (0.3, 0.45, 0.45)):
            F.box("sb_viad", 0, F.W, VTOP - yy - z, VTOP - yy - z + h, d, 0, "FTB", always=True)
        F.box("sb_wall_dk", -0.05, F.W + 0.05, VTOP - yy, VTOP - yy + 0.16, 0.36, 0.25, "FKLRTB", always=True)
        for x in (0, F.W / 2, F.W):
            F.beam("#b4b9b8", (x, 0.1, VTOP - yy), (x, 0.1, VTOP - yy + 1.2), 0.05)
        for z in (0.7, 1.18):
            F.beam("#b4b9b8", (0, 0.1, VTOP - yy + z), (F.W, 0.1, VTOP - yy + z), 0.045, always=True)
        # collision of the piers and what is over the arch
        for x0, x1, z0 in ((0, o.x0, -2.5), (o.x1, F.W, -2.5), (o.x0, o.x1, 3.6)):
            col((*gp(F, x0, 0), yy + z0), (*gp(F, x1, 0), yy + z0), (*gp(F, x1, 0), VTOP + 1), (*gp(F, x0, 0), VTOP + 1))
    # the vault between them: the river frame runs the other way, so its curve is reversed
    os_, or_ = ops
    pts = lambda o: [(o.x1, o.z0)] + o.curve() + [(o.x0, o.z0)]
    A = [Fs.at(x, 0.35, z) for x, z in pts(os_)]
    B = [Fr.at(x, 0.35, z) for x, z in pts(or_)][::-1]
    n = 5
    for j in range(n):
        t0, t1 = j / n, (j + 1) / n
        mx = lambda p, q, t: tuple(p[i] + (q[i] - p[i]) * t for i in range(3))
        for i in range(len(A) - 1):
            top = 1.0 - abs((i + 0.5) / (len(A) - 1) - 0.5) * 1.1
            glow = (max(0.25, top) * (0.65 + 0.35 * math.sin((j + 0.5) / n * math.pi)), 0, 0, 1)
            q = [mx(A[i], B[i], t0), mx(A[i + 1], B[i + 1], t0), mx(A[i + 1], B[i + 1], t1), mx(A[i], B[i], t1)]
            k.face(("sb_vault", glow), q)
    for i in (0, len(A) - 2):
        g = lambda p: (p[0] + k.O[0], -p[1] + k.O[1], p[2])
        u, v = (A[0], B[0]) if i == 0 else (A[-1], B[-1])
        a, b = g(u), g(v)
        col((a[0], a[1], a[2] - 1), (b[0], b[1], b[2] - 1), (b[0], b[1], b[2] + 3.4), (a[0], a[1], a[2] + 3.4))
    if not k.FAR:       # little lights in the ground either side, and the blue strip under the crown
        for j in range(7):
            t = (j + 0.5) / 7
            for i, cc in ((0, ("#2f6bff", "#ff4fae", "#37d0ff")[j % 3]), (-1, ("#37d0ff", "#2f6bff", "#ff4fae")[j % 3])):
                p = tuple(A[i][m] + (B[i][m] - A[i][m]) * t for m in range(3))
                s = 0.25 if i == 0 else -0.25
                d = (A[-1][0] - A[0][0], A[-1][1] - A[0][1])
                l = math.hypot(*d)
                x, yq = p[0] + d[0] / l * s, p[1] + d[1] / l * s
                h = p[2] + 0.4 + 0.075
                k.face(("sb_glow", cc), [(x + 0.07 * math.cos(w * math.pi / 3), yq + 0.07 * math.sin(w * math.pi / 3), h) for w in range(6)])
    # height sign on its pale bracket frame
    F = Fs
    cx, z = F.W / 2, 4.15
    F.box("#c9cdcd", cx - 0.75, cx + 0.75, z - 0.12, z - 0.04, 0.2, 0, "FLRTB")
    for x in (cx - 0.7, cx + 0.62):
        F.box("#c9cdcd", x, x + 0.08, z - 0.5, z + 0.7, 0.16, 0, "FLRT")
    for r, cc, o in ((0.62, "#c0282c", 0.2), (0.44, "#f0f0ee", 0.215)):
        F.f(cc, [(cx - r, -o, z + 0.45 - r * 0.62), (cx + r, -o, z + 0.45 - r * 0.62), (cx, -o, z + 0.45 + r * 1.1)])
    F.text("11'9\"", cx, z + 0.33, 0.225, 0.2, "#17181a", 0.42)
    F.lantern(0.45, 3.3, 0.5, 0.8)


def tree(g, y, h=3.4, r=0.9, birch=False):
    F = Frame(g, (g[0] + 1, g[1]), (g[0], g[1] - 1), y)
    F.cyl("#cfcac0" if birch else "#5d4a3a", 0, 0, 0, h * 0.7, 0.07, 0.04, 6, always=True)
    if not birch:
        for s in (-0.3, 0.3):
            F.beam("#8a6a48", (s, 0, 0), (s, 0, 1.4), 0.06)
    far, k.FAR = k.FAR, False
    for i in range(4 if far else 20):
        a = k.rng.uniform(0, 6.28)
        q = k.rng.uniform(0.1, 0.8) * r
        F.blob(k.rng.choice(["#6f8f3c", "#7d9a44", "#5b7a33", "#88a24c"]), q * math.cos(a), q * math.sin(a), h * k.rng.uniform(0.55, 1.0), r * k.rng.uniform(0.22, 0.42) * (2.2 if far else 1))
    k.FAR = far


def bollard(g, y, h=0.95, r=0.09, c="#2a2c2e"):
    if k.FAR:
        return
    F = Frame(g, (g[0] + 1, g[1]), (g[0], g[1] - 1), y)
    F.cyl(c, 0, 0, -0.1, h, r, r, 8)
    F.cyl(c, 0, 0, h, h + 0.07, r, 0.03, 8)


def shelter(i, y, c, pts=None):
    """A bus shelter: posts, glass and a flat roof, open to the kerb. Or pts: the two front corners and a point behind."""
    if pts:
        F = Frame(*pts, y)
    else:
        r = OUT[i]
        a, b = (r[0], r[1]) if i == 505 else (r[3], r[2])
        F = Frame(a, b, mid(r), y)
    W, D = F.W, 1.3
    F.box(c, -0.1, W + 0.1, 2.35, 2.5, 0.15, D + 0.1, "FKLRTB", always=True)
    for x in (0, W / 3, W * 2 / 3, W - 0.06):
        F.box(c, x, x + 0.06, 0, 2.35, -D + 0.06, D, "FKLR", always=True)
    for x in (0.0, W - 0.06):
        F.box(c, x, x + 0.06, 0, 2.35, 0, 0.06, "FKLR")
    if not k.FAR:
        F.f("rc_clear", [(0, D, 0.3), (W, D, 0.3), (W, D, 2.2), (0, D, 2.2)])
        for x in (0.03, W - 0.03):
            F.f("rc_clear", [(x, 0.1, 0.3), (x, D, 0.3), (x, D, 2.2), (x, 0.1, 2.2)])
        F.box("#8d2f2b", 0.5, W - 0.5, 0.5, 0.56, -(D - 0.45), D - 0.12, "FKLRTB")
    col((*gp(F, 0, D), y), (*gp(F, W, D), y), (*gp(F, W, D), y + 2.4), (*gp(F, 0, D), y + 2.4))


def g_viaduct():
    c1, c2 = (-1251.5, 632.0), (-1236.0, 660.0)
    A, B0, C, D, E = (-1265.6, 626.1), (-1250.9, 651.6), (-1245.8, 658.7), (-1238.3, 672.0), (-1223.0, 679.4)
    viaduct_side((-1284.5, 596.5), A, (-1268, 598), 5.6, [(0.2, 4.6, 2.2, 1.5, "#d9d6cb", "door"), (0.45, 4.6, 2.2, 1.5, "sb_wall_dk", "window"), (0.72, 4.6, 2.2, 1.5, "sb_orange", "")])
    viaduct_side((-1262.5, 588.0), (-1250.6, 615.2), (-1270, 606), 5.6, [(0.2, 5.0, 2.2, 1.7, "sb_orange", "door"), (0.5, 5.0, 2.2, 1.7, "sb_wall_dk", ""), (0.8, 5.0, 2.2, 1.7, "#d3cfc2", "window")])
    k.face("sb_flat", [k.wpt(*p, VDECK) for p in k._ccw([(-1284.5, 596.5), A, (-1250.6, 615.2), (-1262.5, 588.0)])])
    viaduct_side(A, B0, c1, 5.5, [(0.13, 4.6, 2.2, 1.5, "#d9d6cb", "window"), (0.42, 4.6, 2.2, 1.5, "sb_orange", "door"), (0.72, 4.6, 2.2, 1.5, "#cfcbbf", "window")])
    lane_arch()
    viaduct_side(C, D, c2, 5.8, [(0.2, 3.4, 1.6, 1.5, "sb_wall_dk", ""), (0.66, 7.4, 1.3, 1.9, "#dedbd0", "BANKS JOINERY WORKS")])
    viaduct_side(D, E, c2, 6.3, [], VTOP + 0.35)
    # river side
    viaduct_side((-1250.6, 615.2), (-1242.7, 633.8), c1, 5.1, [(0.25, 5.0, 2.2, 1.7, "sb_wall_dk", "door"), (0.7, 5.0, 2.2, 1.7, "#d3cfc2", "window")])
    viaduct_side((-1239.3, 640.5), (-1223.0, 679.4), c2, 5.3, [(0.12, 5.2, 2.3, 1.7, "sb_orange", "door"), (0.32, 5.2, 2.3, 1.7, "#9fb0b2", ""), (0.52, 5.2, 2.3, 1.7, "sb_wall_dk", "window"), (0.72, 5.2, 2.3, 1.7, "#cfcbbf", "door")])
    # the top between the parapets
    k.face("sb_flat", [k.wpt(*p, VDECK) for p in k._ccw([A, B0, (-1242.7, 633.8), (-1250.6, 615.2)])])
    k.face("sb_flat", [k.wpt(*p, VDECK) for p in k._ccw([B0, C, (-1239.3, 640.5), (-1242.7, 633.8)])])
    k.face("sb_flat", [k.wpt(*p, VDECK) for p in k._ccw([C, D, E, (-1239.3, 640.5)])])


def lane_h(z):
    return prof(LANE, z)


def quadstrip(mat, left, right, tone, dy=0.09, hf=None):
    """Paving between two lines of points (left on the left going on), at the lane's heights."""
    hf = hf or (lambda g: lane_h(g[1]))
    for a, b, c, d in zip(left, left[1:], right[1:], right):
        l = math.hypot(b[0] - a[0], b[1] - a[1]) or 1
        dr = ((b[0] - a[0]) / l, (b[1] - a[1]) / l)
        m = (mat, (dr[0] * 0.5 + 0.5, dr[1] * 0.5 + 0.5, tone, 1.0))
        q = [k.wpt(*p, hf(p) + dy) for p in (d, c, b, a)]
        area = sum(q[i][0] * q[(i + 1) % 4][1] - q[(i + 1) % 4][0] * q[i][1] for i in range(4))
        k.face(m, q if area > 0 else q[::-1])
        col(*[(*p, hf(p) + dy) for p in (a, b, c, d)])


def g_lane():
    # setts from the kerb to the arch, on through it, and out to the square
    # (grey granite setts over the whole mouth, from the kerb to the walls either side)
    L = [P(sx(-1249.6), -3.3), (-1247.6, 663.0), (-1246.6, 659.6), (-1245.9, 654.9), (-1239.2, 638.0), (-1236.0, 630.0)]
    R = [P(sx(-1260.4), -3.3), (-1255.6, 659.8), (-1251.2, 654.4), (-1250.2, 652.8), (-1243.0, 635.6), (-1240.6, 630.0)]
    quadstrip("sb_sett", R[:3], [P(sx(-1263.6), -3.45), (-1262.6, 655.2), (-1258.6, 650.2)], 0.8, 0.115)
    quadstrip("sb_sett", [P(sx(-1235.5), -3.4), (-1237.4, 669.2), (-1240.6, 665.6)], L[:3], 0.8, 0.115)
    quadstrip("sb_sett", L[:4], R[:4], 0.8)
    quadstrip("sb_sett", L[3:5], R[3:5], 0.95)
    quadstrip("sb_sett", L[4:], R[4:], 0.8)
    for g in ((-1252.6, 657.4), (-1250.8, 658.9)):
        bollard(g, lane_h(g[1]) + 0.05, 1.0, 0.07)
    bollard((-1249.3, 666.6), 6.2, 0.85, 0.17, "#b3a88f")
    # palisade gate and barrier at the left, lamp column, bin, name plate
    palisade((-1258.6, 655.8), (-1252.2, 654.4), 5.75, 2.2)
    F = Frame((-1252.6, 656.0), (-1251.6, 656.0), (-1252, 650), 5.7)
    F.cyl("#dfe1e0", 0.5, 0, 0, 5.2, 0.07, 0.05, 8, always=True)
    F.box("#dfe1e0", 0.35, 0.65, 5.2, 5.32, 0.5, 0.1, "FKLRTB", always=True)
    F.cyl("#1d1e20", -1.2, -2.0, 0, 1.0, 0.26, 0.28, 8)
    N = Frame((-1261.6, 660.4), (-1259.9, 659.3), (-1262, 655), 6.1)
    N.box("#f0f0ec", 0, 1.5, 0.5, 0.82, 0.03, 0.03, "FKLRTB")
    N.text("BATH HARD LANE", 0.75, 0.66, 0.035, 0.15, "#17181a", 1.35)
    for x in (0.1, 1.35):
        N.box("#17181a", x, x + 0.06, -0.2, 0.8, 0.0, 0.06, "FKLR")
    # planted panel, cabinet, timber gate and yard wall on the right
    V = Frame((-1246.4, 660.8), (-1240.6, 665.6), (-1238, 660), 5.95)
    V.box("#1f3a2a", 0, V.W, -0.3, 3.1, 0.12, 0.12, "FKLRT", always=True)
    V.rect("sb_hedge", 0.12, V.W - 0.12, 0.45, 2.98, -0.14)
    V.box("#1a2420", 0, V.W, 0, 0.42, 0.2, 0, always=True)
    col((*gp(V, 0, 0), 5.5), (*gp(V, V.W, 0), 5.5), (*gp(V, V.W, 0), 9), (*gp(V, 0, 0), 9))
    for i in range(70):
        V.blob(k.rng.choice(["#3f6b2c", "#527d34", "#35582a", "#6a8f3c", "#7a9a4a", "#45703a"]), k.rng.uniform(0.3, V.W - 0.3), -0.18, k.rng.uniform(0.65, 2.8), k.rng.uniform(0.1, 0.24))
    X = Frame((-1240.2, 666.6), (-1239.0, 667.4), (-1238, 660), 6.1)
    X.box("#8d9494", 0, 1.1, 0, 1.45, 0.25, 0.25, "FKLRT", always=True)
    Y = Frame((-1238.4, 668.4), (-1228.6, 673.6), (-1230, 660), 6.2)
    Y.box("#6a4a32", 0, 3.2, 0, 2.1, 0.05, 0.05, "FKLRT", always=True)
    for i in range(1, 20):
        Y.rect("#4c3423", 3.2 * i / 20 - 0.01, 3.2 * i / 20 + 0.01, 0, 2.1, -0.055)
    Y.box("sb_yellow", 3.3, Y.W, -0.5, 2.0, 0.12, 0.12, "FKLR", always=True)
    Y.box("sb_cope", 3.25, Y.W + 0.05, 2.0, 2.12, 0.17, 0.17, "FKLRTB", always=True)
    col((*gp(Y, 0, 0), 5.5), (*gp(Y, Y.W, 0), 5.5), (*gp(Y, Y.W, 0), 8.3), (*gp(Y, 0, 0), 8.3))
    # the small garden between the works and the lane
    s0, s1 = sx(-1279.5), sx(-1261.5)
    n = 5
    for i in range(n):
        a, b = s0 + (s1 - s0) * i / n, s0 + (s1 - s0) * (i + 1) / n
        strip("sb_flag", a, b, -13.5, -5.4, 6.02, 6.06, 0.8)
    # one long low bed beside the street, more shrubs behind it, slender trees
    rows = [(0.05, 0.93, -7.2, 1.5, 0.22, 46), (0.0, 0.55, -11.6, 1.9, 0.1, 30)]
    for f0, f1, d, wd, hh, cnt in rows:
        F = Frame(P(s0 + (s1 - s0) * f0, d), P(s0 + (s1 - s0) * f1, d), P(s0 + (s1 - s0) * (f0 + f1) / 2, d - 5), 6.05)
        F.box("#b9b4a6", 0, F.W, 0, hh, 0, wd, "FKLR", always=True)
        F.f("sb_hedge", [(0.06, 0.06, hh - 0.02), (F.W - 0.06, 0.06, hh - 0.02), (F.W - 0.06, wd - 0.06, hh - 0.02), (0.06, wd - 0.06, hh - 0.02)])
        for i in range(cnt):
            F.blob(k.rng.choice(["#4e6b34", "#6f8f3c", "#5d7a3b", "#a8a046", "#7b8a40", "#8a5a6a"]), k.rng.uniform(0.2, F.W - 0.2), k.rng.uniform(0.25, wd - 0.25), hh + 0.1 + k.rng.uniform(0, 0.2), k.rng.uniform(0.14, 0.34 if d > -9 else 0.6))
        for t_ in (0.2, 0.55, 0.88):
            tree(gp(F, F.W * t_, wd * 0.5), 6.2, k.rng.uniform(3.2, 4.4), 0.8)
        col((*gp(F, 0, 0), 6.0), (*gp(F, F.W, 0), 6.0), (*gp(F, F.W, 0), 6.0 + hh + 0.3), (*gp(F, 0, 0), 6.0 + hh + 0.3))
    F = Frame(P(sx(-1266), -7.2), P(sx(-1264.6), -7.2), P(sx(-1265), -10), 6.05)
    for x in (0.1, 1.2):
        F.box("#3a3d40", x, x + 0.06, 0, 0.9, 0, 0.06, "FKLR")
    F.f("#c9c4b0", [(0, -0.25, 0.8), (1.35, -0.25, 0.8), (1.35, 0.25, 1.15), (0, 0.25, 1.15)])
    shelter(505, 6.05, "#1b1c1e")
    shelter(635, 7.05, "#5f6b75")


def g_square():
    """Beyond the arch: flats 222 and 223, buff paving, timber bollards, leaning lamp columns, birches."""
    t0 = k.tris()
    k.REAR = None
    allround(OUT[223], "sb_redbrown", 6.0, 4, 2.9, 4.2, 1.7, 1.55, "#3a3d42", base="sb_wall", base_h=3.2, balc="#8d9497")
    k.COUNT.append(["223", k.tris() - t0])
    t0 = k.tris()
    allround(OUT[222], "sb_redbrown", 6.2, 4, 2.9, 4.4, 1.7, 1.55, "#3a3d42", base="#3a3d42", base_h=3.3, balc="#e6e6e2")
    # tall white part on the corner facing the square
    a, b = OUT[222][1], OUT[222][2]
    F = Frame(a, b, mid(OUT[222]), 6.2)
    F.box("sb_white", 1.0, 11.0, 3.3, 15.6, 0.25, 0.4, "FKLRT", always=True)
    if not k.FAR:
        for f in range(4):
            for x in (3.0, 6.0, 9.0):
                F.rect(("rc_glass", "#ffb060" if (f + int(x)) % 3 == 0 else "#000000"), x - 0.85, x + 0.85, 4.1 + f * 2.9, 5.7 + f * 2.9, -0.27)
        F.text("QUAYSIDE CAFE", 6.0, 2.9, 0.1, 0.35, "#e6e6e2", 6.0)
    k.COUNT.append(["222", k.tris() - t0])
    # paved square and furniture along the lane
    path = [(-1236.5, 623.5), (-1231.4, 612.6), (-1228, 606.2), (-1216.3, 597), (-1204.6, 587.9), (-1196.5, 581.6)]
    for i, g in enumerate(path):
        q = path[min(i + 1, len(path) - 1)] if i < len(path) - 1 else path[i - 1]
        d = (q[0] - g[0], q[1] - g[1])
        l = math.hypot(*d)
        n = (-d[1] / l, d[0] / l)
        y = max(5.6, lane_h(g[1]) if g[1] > 601 else 6.2)
        for sg in (-1, 1):
            e = (g[0] + n[0] * 3.1 * sg, g[1] + n[1] * 3.1 * sg)
            F = Frame(e, (e[0] + 1, e[1]), (e[0], e[1] - 1), y)
            F.box("#8a6b48", -0.13, 0.13, -0.2, 0.9, 0.13, 0.13, "FKLRT")
        if i % 2 == 1:
            tree((g[0] + n[0] * 4.4, g[1] + n[1] * 4.4), y, 5.2, 1.1, True)
            e = (g[0] - n[0] * 4.0, g[1] - n[1] * 4.0)
            F = Frame(e, (e[0] + 1, e[1]), (e[0], e[1] - 1), y)
            p = [(0, 0, 0), (0.1, 0, 2.2), (0.35, 0, 4.2), (0.85, 0, 6.0)]
            for u, v in zip(p, p[1:]):
                F.beam("#8f9698", u, v, 0.13, always=True)
            for z in (4.4, 5.0, 5.6):
                x = 0.35 + (z - 4.2) * 0.28
                F.box("rc_lamp", x + 0.1, x + 0.4, z, z + 0.08, 0.1, 0.1, "FKLRTB")
            k.LAMPS.append([round(e[0] + 0.7, 2), round(y + 5.3, 2), round(e[1], 2), 0.0, 1.0])

# ------------------------------------------------------------------ beyond the square, and the street's west end

def g_court():
    # 711: a long block of new homes: yellow brick over a white brick ground floor, a flat gable end four storeys high
    ring = [(-1214.4, 518.5), (-1182.5, 552.1), (-1192.7, 561.8), (-1223.4, 526.7)]
    t0 = k.tris()
    k.REAR = None
    y, h, bh = 5.95, 2.85, 3.0
    c = mid(ring)
    top = bh + 3 * h
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        F = Frame(ring[a], ring[b], c, y)
        W = F.W
        end = W < 20
        F.rect("sb_whitebrick", 0, W, -2.0, 0)
        if end:                       # few narrow windows, one black door under a thin canopy
            od, m = Op(W * 0.52, 1.05, 0.05, 2.2), W * 0.3
            F.wall("sb_whitebrick", 0, W, 0, bh, [od], t=0.14)
            F.door(od, "#17191b", 0.14)
            F.box("#1d1f21", od.x0 - 0.25, od.x1 + 0.25, 2.45, 2.55, 0.8, 0, "FLRTB")
            F.box("#e4e4e0", W * 0.72, W * 0.72 + 0.55, 0.9, 1.7, 0.08, 0)
            ops = [Op(m, 0.62, bh + f * h + 0.6, 1.75) for f in range(1, 3)]
            F.wall("sb_ybrick", 0, W, bh, top, ops, t=0.12)
        else:
            n = int(W / 4.0)
            F.wall("sb_whitebrick", 0, W, 0, bh, [Op(W * (i + 0.5) / n, 1.05 if i % 3 == 1 else 1.7, 0.05 if i % 3 == 1 else 0.8, 2.2 if i % 3 == 1 else 1.45) for i in range(n)], t=0.12)
            ops = [Op(W * (i + 0.5) / n + d, w_, bh + f * h + s_, h_) for f in range(3) for i in range(n) for d, w_, s_, h_ in (((-0.8, 1.7, 0.1, 2.15),) if i % 2 == 0 else ((-0.6, 0.62, 0.7, 1.5), (0.7, 1.2, 0.7, 1.5)))]
            F.wall("sb_ybrick", 0, W, bh, top, ops, t=0.12)
            if not k.FAR:
                for i in range(n):
                    o = Op(W * (i + 0.5) / n, 1.05 if i % 3 == 1 else 1.7, 0.05 if i % 3 == 1 else 0.8, 2.2 if i % 3 == 1 else 1.45)
                    if i % 3 == 1:
                        F.door(o, "#26292c", 0.12)
                    else:
                        F.rect(("rc_glass", "#ffb060" if i % 2 else "#000000"), o.x0, o.x1, o.z0, o.z1, 0.12)
                        F.frame(o, "#e4e4e0", 0.12, 0.07, 0.04)
                for f in range(3):
                    for i in range(0, n, 2):
                        F.railing(W * (i + 0.5) / n - 1.9, W * (i + 0.5) / n + 0.3, bh + f * h + 0.08, 1.05, 1.0, "#1d1f21", 0.2)
        if not k.FAR:
            for o in ops:
                F.rect(("rc_glass", "#ffb060" if k.rng.random() < 0.35 else "#000000"), o.x0, o.x1, o.z0, o.z1, 0.12)
                F.frame(o, "#e4e4e0", 0.12, 0.07, 0.04)
                F.bars(o, "#e4e4e0", 0.12, 1 if o.w > 1 else 0, 0, 0.05)
    # a single dark slope, high along the river side
    rise = 3.2
    hz = {0: rise, 1: rise, 2: 0.0, 3: 0.0}
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        F = Frame(ring[a], ring[b], c, y)
        la = F.loc(ring[a])[0]
        l0, l1 = (hz[a], hz[b]) if abs(la) < 0.01 else (hz[b], hz[a])
        if l0 + l1 > 0:
            F.f("sb_ybrick", [p for p in ((0, 0, top), (F.W, 0, top), (F.W, 0, top + l1), (0, 0, top + l0))][: 4 if l0 * l1 else None] if l0 * l1 else ([(0, 0, top), (F.W, 0, top), (0, 0, top + l0)] if l0 else [(0, 0, top), (F.W, 0, top), (F.W, 0, top + l1)]))
        F.f("#2b2d30", [(-0.15, -0.15, top + l0 - 0.1), (F.W + 0.15, -0.15, top + l1 - 0.1), (F.W + 0.15, -0.15, top + l1 + 0.16), (-0.15, -0.15, top + l0 + 0.16)])
    F = Frame(ring[0], ring[1], c, y)
    q = [(-0.15, -0.15, top + rise + 0.16), (F.W + 0.15, -0.15, top + rise + 0.16)]
    e, g = [F.loc(ring[j]) for j in (2, 3)]
    if e[0] < g[0]:
        e, g = g, e
    F.f("sb_slate", q + [(e[0] + 0.15, e[1] + 0.15, top + 0.16), (g[0] - 0.15, g[1] + 0.15, top + 0.16)])
    solid(ring, y - 1, y + top)
    k.COUNT.append(["711", k.tris() - t0])


def prail(pts, y):
    """Black pedestrian guard rail along the kerb."""
    for a, b in zip(pts, pts[1:]):
        F = Frame(a, b, ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2 + 3), y)
        col((*a, y - 0.3), (*b, y - 0.3), (*b, y + 1.0), (*a, y + 1.0))
        n = max(1, round(F.W / 2.0))
        for i in range(n + 1):
            F.beam(IRON, (F.W * i / n, 0, -0.2), (F.W * i / n, 0, 1.1), 0.07, always=True)
        for z in (0.15, 1.0):
            F.beam(IRON, (0, 0, z), (F.W, 0, z), 0.045, always=True)
        for i in range(int(F.W / 0.16)):
            F.beam(IRON, (0.08 + i * 0.16, 0, 0.15), (0.08 + i * 0.16, 0, 1.0), 0.016)


def g_west():
    k.REAR = None
    # two shelters the map does not have: beside the car park, and across the road in front of the Victorian building
    shelter(0, 5.1, "#1b1c1e", ((-1468.6, 515.9), (-1465.0, 518.6), (-1468.8, 520.4)))
    shelter(0, 4.95, "#1b1c1e", ((-1478.6, 497.4), (-1475.0, 499.4), (-1475.4, 495.2)))
    prail([(-1530.4, 486.2), (-1523.4, 485.6), (-1516.6, 487.6)], 5.05)


GROUPS = {n: (round(st(sx((a + b) / 2))[0], 1), round(st(sx((a + b) / 2))[1], 1), (lambda n=n: deck(n))) for n, (a, b) in DECK.items()}
GROUPS["north"] = (-1290.0, 640.0, lambda: [north_strip(sx(a), sx(b), c, m) for a, b, c, m in ((-1452, -1312.5, True, "sb_flag"), (-1312.5, -1306, False, "sb_flag"), (-1306, -1263.0, True, "sb_flag"), (-1263.0, -1249.5, False, "sb_sett"), (-1249.5, -1178.5, True, "sb_flag"))])
GROUPS["banks_w"] = (-1445.0, 555.0, g_west_banks)
GROUPS["banks_w2"] = (-1400.0, 590.0, g_west_banks2)
GROUPS["banks_mid"] = (-1360.0, 612.0, g_mid_banks)
GROUPS["banks_e"] = (-1328.0, 640.0, g_east_terrace)
GROUPS["pub"] = (-1290.0, 665.0, g_pub_row)
GROUPS["pair"] = (-1273.0, 675.0, g_red_pair)
GROUPS["whites"] = (-1250.0, 688.0, g_white_houses)
GROUPS["bridge_e"] = (-1195.0, 712.0, g_bridge_east)
GROUPS["starhill"] = (-1525.0, 505.0, g_star_hill)
GROUPS["north_w"] = (-1450.0, 505.0, g_north_west)
GROUPS["modern"] = (-1390.0, 555.0, g_modern)
GROUPS["lintels"] = (-1355.0, 588.0, g_white_lintels)
GROUPS["newflats"] = (-1318.0, 613.0, g_new_flats)
GROUPS["optical"] = (-1292.0, 628.0, g_optical)
GROUPS["viaduct"] = (-1245.0, 648.0, g_viaduct)
GROUPS["lane"] = (-1255.0, 658.0, g_lane)
GROUPS["square"] = (-1218.0, 590.0, g_square)
GROUPS["court"] = (-1203.0, 540.0, g_court)
GROUPS["west"] = (-1480.0, 505.0, g_west)



# A near model this heavy is written as several files, cut across the street's length with nothing left out: name, then
# name_2, name_3 ... (MORE in lm_sv_banks.gd puts them together again).
PARTS = {"deck3": 4, "lintels": 2}


def export_parts(models, name):
    n = PARTS[name]
    V, F, M, C = list(k._V), list(k._F), list(k._M), list(k._C)
    order = sorted(range(len(F)), key=lambda i: sum(V[j][0] for j in F[i]) / len(F[i]))
    total = sum(len(f) - 2 for f in F)
    piece = [[] for _ in range(n)]
    done = 0
    for i in order:
        piece[min(n - 1, done * n // total)].append(i)
        done += len(F[i]) - 2
    out = []
    for q in range(n):
        k._V[:], k._F[:], k._M[:], k._C[:] = [], [], [], []
        for i in sorted(piece[q]):
            b = len(k._V)
            k._V.extend(V[j] for j in F[i])
            k._F.append(tuple(range(b, b + len(F[i]))))
            k._M.append(M[i])
            k._C.append(C[i])
        nm = "sb_" + name + ("" if q == 0 else "_%d" % (q + 1))
        out.append(k.export(os.path.join(models, nm + ".glb"), nm))
    k._V[:], k._F[:], k._M[:], k._C[:] = V, F, M, C
    return out

def run():
    want = [a for a in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []) if a]
    models = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "models"))
    jp = os.path.join(HERE, "sv_banks.json")
    data = json.load(open(jp)) if want and os.path.exists(jp) else {}
    log = []
    walks = data.get("_walk", {})
    for name, (ox, oz, fn) in GROUPS.items():
        if want and name not in want:
            continue
        for far in (False, True):
            k.FAR = far
            k.reset((ox, oz))
            if not far:
                WALK.clear()
            fn()
            if not far and name in PARTS:
                log += export_parts(models, name)
            else:
                log.append(k.export(os.path.join(models, "sb_%s%s.glb" % (name, "_far" if far else "")), "sb_%s%s" % (name, "_far" if far else "")))
            if not far:
                data[name] = {"origin": [ox, oz], "signs": list(map(list, k.SIGNS)), "lamps": list(map(list, k.LAMPS))}
                walks[name] = [[[round(c, 3) for c in p] for p in f] for f in WALK]
                log += ["   %s: %d" % tuple(c) for c in k.COUNT]
    data["_walk"] = walks
    json.dump(data, open(jp, "w", newline="\n"))
    # one collision mesh for everything, in game x, z about the origin (-1300, 640)
    k.FAR = False
    k.reset((-1300.0, 640.0))
    for name in GROUPS:
        for f in walks.get(name, []):
            k.face("sb_walk", [(p[0] + 1300.0, p[1] + 640.0, p[2]) for p in f])
    log.append(k.export(os.path.join(models, "sb_walk.glb"), "sb_walk"))
    return log


try:
    out = run()
except Exception:
    out = [traceback.format_exc()]
open(os.path.join(HERE, "sv_banks.log.tmp"), "w").write("\n".join(out))
os.replace(os.path.join(HERE, "sv_banks.log.tmp"), os.path.join(HERE, "sv_banks.log"))
"""Fail closed on sensitive Android permissions before exposing a test APK."""
from pathlib import Path
import re
import sys
p=Path(sys.argv[1])
s=p.read_text()
blocked=re.compile(r"android\.permission\.(?:INTERNET|ACCESS_NETWORK_STATE|ACCESS_WIFI_STATE|CHANGE_WIFI_STATE|READ_CONTACTS|WRITE_CONTACTS|GET_ACCOUNTS|ACCESS_MEDIA_LOCATION|ACCESS_FINE_LOCATION|ACCESS_COARSE_LOCATION|ACCESS_BACKGROUND_LOCATION|MANAGE_EXTERNAL_STORAGE|READ_PHONE_STATE|READ_PHONE_NUMBERS|READ_SMS|SEND_SMS|RECEIVE_SMS|RECORD_AUDIO|QUERY_ALL_PACKAGES|FOREGROUND_SERVICE_MEDIA_PROJECTION|PROJECT_MEDIA|ACCESS_ADSERVICES_[A-Z_]+)\b|com\.google\.android\.gms\.permission\.AD_ID\b")
bad=sorted(set(blocked.findall(s)))
if bad:
    raise SystemExit("Permisos prohibidos: "+", ".join(bad))
print("No se detectaron permisos prohibidos en el manifiesto compilado.")

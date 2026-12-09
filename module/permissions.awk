# Inputs: dumpsys package permissions, then dumpsys package <target>.
FNR == NR {
  if ($1 == "Permission" && $2 ~ /^\[/) {
    name=$2; sub(/^\[/,"",name); sub(/\]$/,"",name)
    owner=""
  }
  if ($1 ~ /^sourcePackage=/) { owner=$1; sub(/^sourcePackage=/,"",owner) }
  if (name != "" && owner == "android" && $0 ~ /prot=[^ ]*\|privileged([| ]|$)/) {
    privileged[name]=1
  }
  next
}
$0 ~ /^    requested permissions:[[:space:]]*$/ { requested=1; next }
requested && $0 !~ /^      [^ ]/ { requested=0 }
requested && NF == 1 && $1 ~ /^[A-Za-z0-9_.]+$/ && ($1 in privileged) { wanted[$1]=1 }
END {
  target="android.permission.BLUETOOTH_PRIVILEGED"
  if (!(target in wanted)) exit 2
  print "<?xml version=\"1.0\" encoding=\"utf-8\"?>"
  print "<permissions>"
  print "  <privapp-permissions package=\"com.samsung.wearable.watchuniteplugin\">"
  print "    <permission name=\"" target "\" />"
  for (p in wanted) if (p != target) print "    <deny-permission name=\"" p "\" />"
  print "  </privapp-permissions>"
  print "</permissions>"
}

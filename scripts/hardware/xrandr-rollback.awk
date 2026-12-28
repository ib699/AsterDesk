# Restore XRandR's live framebuffer, output modes, transforms, and rotation.
function arg(name, value) { print name; if (length(value)) print value }
function finish() {
    if (active && count != 3) invalid=1
    if (active && count == 3) {
        arg("--transform", matrix)
        if (filter != "") arg("--filter", filter)
        if (pan != "") arg("--panning", pan)
    }
}
NR==1 {
    for (i=1; i<=NF; i++) if ($i=="current") {
        h=$(i+3); sub(/,$/, "", h)
        arg("--fb", $(i+1) "x" h)
        framebuffer=1
    }
}
/^[A-Za-z0-9_.-]+ (connected|disconnected|unknown connection)( |$)/ {
    finish()
    filter=""; pan=""; matrix=""; count=0; active=0
    arg("--output", $1)
    if (!match($0, /[0-9]+x[0-9]+[+-][0-9]+[+-][0-9]+[[:space:]]+\(0x[0-9a-fA-F]+\)[[:space:]]+(normal|left|right|inverted)/)) {
        if ($0 ~ /[0-9]+x[0-9]+[+-][0-9]+[+-][0-9]+/) invalid=1
        arg("--off",""); next
    }
    active=1
    loc=substr($0,RSTART,RLENGTH)
    reflection=substr($0,RSTART+RLENGTH)
    split(loc, words, /[[:space:]]+/)
    position=words[1]; sub(/^[0-9]+x[0-9]+/, "", position)
    match(position, /^[+-][0-9]+/)
    px=substr(position, 1, RLENGTH)+0; py=substr(position, RLENGTH+1)+0
    mode=words[2]; gsub(/[()]/, "", mode)
    arg("--mode",mode); arg("--pos",px "x" py); arg("--rotate",words[3])
    reflect=""
    sub(/\(.*/, "", reflection)
    if (reflection ~ /X axis/) reflect=reflect "x"
    if (reflection ~ /Y axis/) reflect=reflect "y"
    arg("--reflect",length(reflect)?reflect:"normal")
    if ($0 ~ / primary /) { arg("--primary",""); primary=1 }
    next
}
active && /Transform:/ {
    matrix=$(NF-2) "," $(NF-1) "," $NF
    if (getline>0 && NF==3) { matrix=matrix "," $1 "," $2 "," $3; count=2 }
    if (getline>0 && NF==3) { matrix=matrix "," $1 "," $2 "," $3; ++count }
    next
}
active && /^[[:space:]]+filter:[[:space:]]+(nearest|bilinear)/ { filter=$2 }
active && /^[[:space:]]+[Pp]anning:[[:space:]]+/ { pan=$2 }
END { finish(); if (!primary) arg("--noprimary",""); exit (!framebuffer || invalid) }

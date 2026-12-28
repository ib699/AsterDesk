# Print each JSON scalar as a slash-delimited path and a tab-separated value.
# String escapes remain encoded so records cannot contain tabs or newlines.
function fail() { print "Invalid JSON" > "/dev/stderr"; exit 1 }
function token(    matchtext) {
    sub(/^[[:space:]]+/, "", input)
    if (!match(input, /^("(\\.|[^"\\])*"|-?[0-9]+(\.[0-9]+)?([Ee][+-]?[0-9]+)?|true|false|null|[][{},:])/)) fail()
    matchtext = substr(input, 1, RLENGTH)
    input = substr(input, RLENGTH + 1)
    return matchtext
}
function parse(path, value,    key, next_token, position) {
    if (value == "{") {
        next_token = token()
        if (next_token == "}") return
        while (1) {
            if (next_token !~ /^"/ || token() != ":") fail()
            key = substr(next_token, 2, length(next_token)-2)
            parse(path "/" key, token())
            next_token = token()
            if (next_token == "}") return
            if (next_token != ",") fail()
            next_token = token()
        }
    }
    if (value == "[") {
        next_token = token()
        if (next_token == "]") return
        while (1) {
            parse(path "/" ++position, next_token)
            next_token = token()
            if (next_token == "]") return
            if (next_token != ",") fail()
            next_token = token()
        }
    }
    if (value ~ /^[][},:]$/) fail()
    if (value ~ /^"/) value = substr(value, 2, length(value)-2)
    print path "\t" value
}
{ input = input $0 "\n" }
END {
    parse("", token())
    if (input !~ /^[[:space:]]*$/) fail()
}

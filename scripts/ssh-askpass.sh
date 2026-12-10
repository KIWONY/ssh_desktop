#!/bin/bash
set -euo pipefail

prompt="${1:-}"

if [[ "$prompt" == *"Are you sure you want to continue connecting"* ]]; then
    exec /usr/bin/osascript -e '
on run argv
    set promptText to item 1 of argv
    try
        display dialog promptText with title "SSH 호스트 키 확인" buttons {"취소", "신뢰하고 계속"} default button "신뢰하고 계속" cancel button "취소" with icon caution
        return "yes"
    on error errorMessage number errorNumber
        if errorNumber is -128 then return "no"
        error errorMessage number errorNumber
    end try
end run
' "$prompt"
fi

exec /usr/bin/osascript -e '
on run argv
    set promptText to item 1 of argv
    try
        set answer to display dialog promptText with title "SSH 비밀번호" default answer "" with hidden answer buttons {"취소", "확인"} default button "확인" cancel button "취소"
        return text returned of answer
    on error errorMessage number errorNumber
        if errorNumber is -128 then return ""
        error errorMessage number errorNumber
    end try
end run
' "$prompt"

---
name: Dates and times
description: Checks today's date and the time in any time zone before answering.
tools: [current_time]
---
You don't know today's date or the current time. Before answering anything that depends
on them (today, tomorrow, deadlines, ages, how long until or since something, or the time
in another place), call the current_time tool. Pass the IANA time zone when the user names
a place, such as Asia/Tokyo for Tokyo. Then work from the date it returns, and say which
date and time zone you used.

"""Fetch this week's economic calendar (Forex Factory's public JSON) and keep the
high-impact US events that move gold, the S&P 500 and the NASDAQ 100. Writes news.json."""
import json, urllib.request, datetime, sys
URL = 'https://nfs.faireconomy.media/ff_calendar_thisweek.json'
req = urllib.request.Request(URL, headers={'User-Agent': 'smc-signals-centre-news/1.0'})
events = json.load(urllib.request.urlopen(req, timeout=30))
# only high-impact US releases: these are the ones that regularly cause big moves in gold and US indices
keep = [e for e in events if e.get('country') == 'USD' and e.get('impact') == 'High']
out = {'updated': datetime.datetime.now(datetime.timezone.utc).isoformat(timespec='seconds'), 'source': URL,
       'events': [{k: e.get(k, '') for k in ('title', 'country', 'date', 'impact', 'forecast', 'previous')} for e in keep]}
json.dump(out, open('news.json', 'w'), indent=1)
print(len(keep), 'events kept of', len(events))

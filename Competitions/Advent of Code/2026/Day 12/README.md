This one cracked me HARD! But the problem is so pretty that I refused to take a
look at hints and left to try again on my vacation \o/.

Hello again, vacation Nelson here and I spent most of 13th and 17th on it and
realized a bit to late that there are simply TOO MANY (n^9!) possible starts.

I was trying hard to do some sort of "recursive" Dijsktra where each
iteration builds a table distance from all entrances in a way that I only need
to maintain (big_pos, small_pos, room).\
And it probably still works but I eventually realized that the edges on the
graph explode very fast.\
So, I took a look at the input and the Christmas miracle is still there hahaha.

It turns out that on ALL recursion levels, all grid will have exactly 0, 2 or 4
entrances and they're exactly at:

|   i |    j |
|-----|-----|
|   0 | mid |
| mid |   0 |
| mid | n-1 |
| n-1 | mid |

That makes the problem A LOT easier since all recursion levels connect at
predictable places and we can drop the tricky "small_pos" from the table \o/.

Hello again, in the end, I did the "recursive" Dijkstra anyways but the input
property simplified the code significantly so that I only need to compute
distances for 4 entrances.

Yet again, another problem for the list of best problems. I'm looking forward to
the challenge of animating this one \o/.

### Zig conclusion
This time I used AutoHashmap so simplify the Dijkstra memo and graph. It's
slower but coding was MUCH easier. I'll likely use Zig again next year and using
AutoHashmap will likely be my strategy for most dynamic things which I think
while coding hahaha.

### 2026 conclusion
Again, one of the best years so far \o/. I'm looking forward to 2027 \o/.\
Thank you so much again, Eric!
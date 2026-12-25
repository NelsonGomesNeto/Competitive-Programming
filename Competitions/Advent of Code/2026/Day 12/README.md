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

|   i |   j |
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

### Optimizations?
I couldn't think of any algorithmic optimization, so I dove deep into memory
optimizations.
My first solution used AutoHashmap to avoid the boilerplate on Matrices. It
boosts experimentation SO MUCH. Incremental optimizations:

1. Suprinsingly, it's incredibly fast -> 720ms;
2. Then, I used enums for Directions -> 630ms;
3. Replacing [][] by [] (for locality) had no improvements (likely because I had
[][][] before getting to the [][] -> [] haha) -> 630ms;
4. I wrote a simple Matrix lib (this was FUN). Using it just on the input -> 580ms;
5. Use a fixed array instead of ArrayList on the graph's edges -> 520ms;
6. Use Matrix lib on input, graph and dist_memo -> 370ms!!

I had so much fun writing these optimizations and they allowed me to learn more
about low-level stuff and Zig \o/.

I'm really satisfied with this one \o/.

### Zig conclusion
This time I used AutoHashmap so simplify the Dijkstra memo and graph. It's
slower but coding was MUCH easier. I'll likely use Zig again next year and using
AutoHashmap will likely be my strategy for most dynamic things which I think
while coding hahaha.

### 2026 conclusion
Again, one of the best years so far \o/. I'm looking forward to 2027 \o/.\
Thank you so much again, Eric!
Definitely one of the BEST problems in the history of Advent of Code.\
Button smashing is fun hahaha.

I recursively bruted all button combinations on part 1 and that runs in just
40ms.

Part 2 I switched to a BFS to explore more Zig and it ran in 650ms (150ms with
compiler optimizations).

### Fun fact
My accepted solution on part 2 had a bug on my BFS: both PUSH and POP were at
the BACK. So, my queue became a stack HAHAHAHAHHA.\
Surprisingly, it's possible to reach all the same numbers with "just" 10K
presses :rip:.\
Also surprisingly, it ran in just 1.5s (800ms with compiler optimizations!!).\
3rd surprisingly, it also fits in less than 1G of memory usage!\
4th surpisingly, `1` took 1987 presses! Despite having a literal single press
button `0->1` hahahaha. `1` triggered me to debug why it was taking that many
presses.

### Zig exploration
I solved part 1 with a recursive DFS and part 2 with a standard BFS.\
There are a couple hiccups on managing memory manually. Zig's errors can be
convoluted at some times but tracing back to where exactly the memory was
allocated helps A LOT to find what we're missing to deallocate and made me aware
of the ton of hidden magic behind other languages.

Despite the extra code to handle the memory, the code is surprisingly readable.
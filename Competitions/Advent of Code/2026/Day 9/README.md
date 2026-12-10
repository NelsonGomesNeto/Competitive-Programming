Yet again, this I almost lost my sanity with this one hahahaha.

Parsing and part 1 was easy but part 2 got me HARD hahaha.

I thought a clever DFS could close the circuit but there are simply too many
combinations to test. I optimized it extensively but the closest it got was 80%
done. Considering that the last steps are exponentially harder (a wrong choice
at the first guess requires you to finish testing EVERYTHING before the first
again) :(.

I admit again that I had to peek through a hint on Reddit again hahahaha. \
And yup, just a tiny step further of logic pure amazing logic:
  You don't want to close the loops, you want to AVOID the loops.
Once you add this rule to part 1, part 2 falls in 100ms without compiler
optimizations and 10ms with them.

This one also goes for the "best problems" list \o/.

TODO: use enums and clean-up the Zig code.
What a COOL problem. But I admit that I read part 1 and immediately thought:
OMG, can I use the printer multiple times???

Fortunately, it turns out we can only use it once so we can solve it in O(n^2)
by simply testing all the prefixes.

BUT I was REALLY afraid that part 2 was going to allow using the printer
multiple times hahahaha. Specially because I was going to have a short time
today.

Fortunately again, part 2 was part 1 with a bigger input which was more than
okay for O(n^2) and runs in 58ms (without compiler optimizations \o/).

### Zig exploration

I took this time to play a bit more with Zig and oh boy what a nice language
it is hahaha.
I lost count of the amount of times that I had to do something like:
```c++
bool valid = true;
for (...) {
  valid = false;
  if (!valid) break;
}
// use `valid`
```
Or even something like:
```c++
bool valid = [&]() {
  for (...) {
    if (...) return false;
  }
  return true;
}();
// use `valid`
```
And Zig makes that SO much simpler:
```zig
const valid = for (...) {
  if (...) break false;
} else true;
// use `valid`
```

Another neat thing is the error propagation. Considering that C++ wraps many
real errors like allocation. Zig does a nice job to make it safe, simple and not
a lot more verbose.
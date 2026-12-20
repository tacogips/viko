package main

import "core:fmt"
import a "../../animation"

main :: proc() {
 for x in ([6]f64{-1.5707963267948966, -1.0, -0.5, 0.5, 1.0, 1.5707963267948966}) {
  for degree in ([4]int{1, 3, 5, 7}) {
   s := a.taylor_sample(x, degree)
   fmt.printf("%.17g %d %.17g %.17g %.17g %.17g\n", x, degree, s.sine, s.term, s.polynomial, s.error)
  }
 }
}

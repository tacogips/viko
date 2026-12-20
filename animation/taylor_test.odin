#+test
package animation

import "core:math"
import "core:testing"

@(test)
taylor_boundaries_and_values :: proc(t: ^testing.T) {
	for boundary in ([3]u64{3000, 6000, 9000}) {
		degree := int(boundary / 3000) * 2 + 1
		testing.expect(t, taylor_stage(boundary-1, 12000) == degree-2)
		testing.expect(t, taylor_stage(boundary, 12000) == degree)
		testing.expect(t, taylor_stage(boundary+1, 12000) == degree)
	}
	testing.expect(t, taylor_stage(12000, 12000) == 7)
	testing.expect(t, taylor_stage(5, 5) == 7)
	previous := 1.0
	for degree in ([4]int{1,3,5,7}) {
		s := taylor_sample(1.5, degree)
		testing.expect(t, math.abs(s.error) < previous)
		testing.expect(t, (s.error < 0) == (degree == 1 || degree == 5))
		previous = math.abs(s.error)
		z := taylor_sample(0, degree)
		testing.expect(t, z.term == 0 && z.polynomial == 0 && z.error == 0)
	}
}

@(test)
taylor_independent_values_and_seek :: proc(t: ^testing.T) {
	// At x = -1, these are the exact rational truncations and last terms.
	polynomials := [4]f64{-1, -5.0/6, -101.0/120, -4241.0/5040}
	terms := [4]f64{-1, 1.0/6, -1.0/120, 1.0/5040}
	for degree, i in ([4]int{1, 3, 5, 7}) {
		s := taylor_sample(-1, degree)
		testing.expect(t, math.abs(s.polynomial-polynomials[i]) < 1e-14)
		testing.expect(t, math.abs(s.term-terms[i]) < 1e-14)
		testing.expect(t, math.abs(s.error-(math.sin(f64(-1))-polynomials[i])) < 1e-14)
	}
	// Non-divisible duration, backwards seeks, repeated seeks, and clamping.
	ages := [9]u64{0, 3, 6, 8, 10, 6, 2, 6, 99}
	degrees := [9]int{1, 3, 5, 7, 7, 5, 1, 5, 7}
	for age, i in ages {
		testing.expect(t, taylor_stage(age, 10) == degrees[i])
	}
	testing.expect(t, taylor_stage(99, 0) == 1)
}

@(test)
taylor_full_numeric_grid_and_max_duration :: proc(t: ^testing.T) {
 maximum := ~u64(0)
 for n in 1..=3 {
  boundary := (maximum/4)*u64(n) + ((maximum%4)*u64(n)+3)/4
  testing.expect_value(t,taylor_stage(boundary-1,maximum),2*n-1)
  testing.expect_value(t,taylor_stage(boundary,maximum),2*n+1)
  testing.expect_value(t,taylor_stage(boundary+1,maximum),2*n+1)
 }
 testing.expect_value(t,taylor_stage(0,12000),1)
 testing.expect_value(t,taylor_stage(11999,12000),7)
 testing.expect_value(t,taylor_stage(12001,12000),7)
 testing.expect_value(t,taylor_stage(maximum,maximum),7)
 visual,ok:=resolve("taylor")
 testing.expect(t,ok && visual==.Taylor)
 for x in ([7]f64{0,-0.5,0.5,-1.5,1.5,-math.PI/2,math.PI/2}) {
  powers := [4]f64{x,-x*x*x/6,x*x*x*x*x/120,-x*x*x*x*x*x*x/5040}
  sum:f64=0
  for degree,i in ([4]int{1,3,5,7}) {
   sum+=powers[i]
   s:=taylor_sample(x,degree)
   testing.expect(t,math.abs(s.sine-math.sin(x))<1e-12)
   testing.expect(t,math.abs(s.term-powers[i])<1e-12)
   testing.expect(t,math.abs(s.polynomial-sum)<1e-12)
   testing.expect(t,math.abs(s.error-(math.sin(x)-sum))<1e-12)
  }
 }
 // Disable allocation only during the pure sampling loop.
 saved:=context.allocator
 context.allocator={}
 valid:=true
 for i in 0..<1000 {
  s:=taylor_sample(f64(i)/1000,7)
  if s.polynomial!=s.polynomial || taylor_stage(u64(i),1000)<1 {valid=false}
 }
 context.allocator=saved
 testing.expect(t,valid)
}

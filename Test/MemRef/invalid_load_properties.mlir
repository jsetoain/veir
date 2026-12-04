// RUN: not veir-opt %s 2>&1 | filecheck %s

// CHECK: memref: expected no properties, but got 1 property
"builtin.module"() ({
  "func.func"() <{sym_name = "main", function_type = (memref<f32>) -> ()}> ({
  ^bb0(%m: memref<f32>):
    %0 = "memref.load"(%m) <{unexpected = true}> : (memref<f32>) -> f32
    "func.return"() : () -> ()
  }) : () -> ()
}) : () -> ()

// RUN: not veir-opt %s 2>&1 | filecheck %s
// RUN: MLIR_INVALID

"builtin.module"() ({
  "func.func"() <{sym_name = "main", function_type = (memref<4x8xf32>, index, f32) -> ()}> ({
  ^bb0(%m: memref<4x8xf32>, %i: index, %f: f32):
    %0 = "memref.store"(%f, %m, %i, %i) : (f32, memref<4x8xf32>, index, index) -> f32
    "func.return"() : () -> ()
  }) : () -> ()
}) : () -> ()

// CHECK: memref.store: Expected 0 result(s)

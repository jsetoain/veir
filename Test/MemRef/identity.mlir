// RUN: VEIR_ROUNDTRIP
// RUN: MLIR_ROUNDTRIP

// CHECK:      ^{{.*}}(%[[M:[^ ]+]] : memref<4x8xf32>, %[[F:[^ ]+]] : f32):
// CHECK-NEXT: %[[C0:[^ ]+]] = "arith.constant"() <{"value" = 0 : index}> : () -> index
// CHECK-NEXT: %[[C1:[^ ]+]] = "arith.constant"() <{"value" = 1 : index}> : () -> index
// CHECK-NEXT: %[[A:[^ ]+]] = "memref.alloc"() {{.*}}: () -> memref<3x3xf32>
// CHECK-NEXT: %[[S:[^ ]+]] = "memref.alloc"() {{.*}}: () -> memref<f32>
// CHECK-NEXT: "memref.load"(%[[M]], %[[C0]], %[[C1]]) : (memref<4x8xf32>, index, index) -> f32
// CHECK-NEXT: "memref.store"(%[[F]], %[[M]], %[[C0]], %[[C1]]) : (f32, memref<4x8xf32>, index, index) -> ()
// CHECK-NEXT: "memref.store"(%[[F]], %[[S]]) : (f32, memref<f32>) -> ()
// CHECK-NEXT: "memref.load"(%[[S]]) : (memref<f32>) -> f32
// CHECK-NEXT: "memref.dealloc"(%[[A]]) : (memref<3x3xf32>) -> ()
// CHECK-NEXT: "memref.dealloc"(%[[S]]) : (memref<f32>) -> ()

"builtin.module"() ({
  "func.func"() <{function_type = (memref<4x8xf32>, f32) -> (), sym_name = "all"}> ({
  ^bb0(%m: memref<4x8xf32>, %f: f32):
    %c0 = "arith.constant"() <{value = 0 : index}> : () -> index
    %c1 = "arith.constant"() <{value = 1 : index}> : () -> index
    %a = "memref.alloc"() : () -> memref<3x3xf32>
    %s = "memref.alloc"() : () -> memref<f32>
    %0 = "memref.load"(%m, %c0, %c1) : (memref<4x8xf32>, index, index) -> f32
    "memref.store"(%f, %m, %c0, %c1) : (f32, memref<4x8xf32>, index, index) -> ()
    "memref.store"(%f, %s) : (f32, memref<f32>) -> ()
    %1 = "memref.load"(%s) : (memref<f32>) -> f32
    "memref.dealloc"(%a) : (memref<3x3xf32>) -> ()
    "memref.dealloc"(%s) : (memref<f32>) -> ()
    "func.return"() : () -> ()
  }) : () -> ()
}) : () -> ()

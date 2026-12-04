// RUN: VEIR_ROUNDTRIP

// CHECK: "memref.alloc"() <{"operandSegmentSizes" = array<i32: 0, 0>}> : () -> memref<3x3xf32>
"builtin.module"() ({
  %0 = "memref.alloc"() <{operandSegmentSizes = array<i32: 0, 0>}> : () -> memref<3x3xf32>
}) : () -> ()

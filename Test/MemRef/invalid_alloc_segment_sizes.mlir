// RUN: not veir-opt %s 2>&1 | filecheck %s

// CHECK: memref.alloc: operandSegmentSizes describes 1 operands, got 0
"builtin.module"() ({
  %0 = "memref.alloc"() <{operandSegmentSizes = array<i32: 1, 0>}> : () -> memref<3x3xf32>
}) : () -> ()

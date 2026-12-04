// RUN: not veir-opt %s 2>&1 | filecheck %s

// CHECK: memref.alloc: unexpected property 'unexpected'
"builtin.module"() ({
  %0 = "memref.alloc"() <{unexpected = true}> : () -> memref<3x3xf32>
}) : () -> ()

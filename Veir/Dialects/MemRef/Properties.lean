module

public import Veir.IR.Attribute
public import Std.Data.HashMap

/-!
# Properties of `memref` operations
-/

namespace Veir

public section

/--
  Properties of `memref.alloc`.

  In MLIR, `memref.alloc` has `AttrSizedOperandSegments`: its operands are split
  into dynamic sizes and symbol operands, so MLIR's generic printer always emits
  `operandSegmentSizes`. VeIR only models static shapes, so both segments must be
  empty. The property is optional so that hand-written IR may omit it, and is
  printed back only when it was present.
-/
structure MemRefAllocProperties where
  operandSegmentSizes : Option DenseArrayAttr := none
deriving Inhabited, Repr, Hashable, DecidableEq

def MemRefAllocProperties.fromAttrDict (attrDict : Std.HashMap ByteArray Attribute) :
    Except String MemRefAllocProperties := do
  for (key, _) in attrDict.toList do
    if key ≠ "operandSegmentSizes".toUTF8 then
      throw s!"memref.alloc: unexpected property '{String.fromUTF8! key}'"
  match attrDict["operandSegmentSizes".toUTF8]? with
  | none => return {}
  | some (.denseArrayAttr sizes) => return { operandSegmentSizes := some sizes }
  | some attr =>
    throw s!"memref.alloc: expected 'operandSegmentSizes' to be a dense array attribute, but got {attr}"

def MemRefAllocProperties.toAttrDict (props : MemRefAllocProperties) :
    Std.HashMap ByteArray Attribute :=
  match props.operandSegmentSizes with
  | none => Std.HashMap.emptyWithCapacity 0
  | some sizes => (Std.HashMap.emptyWithCapacity 1).insert "operandSegmentSizes".toUTF8
      (.denseArrayAttr sizes)

end

end Veir

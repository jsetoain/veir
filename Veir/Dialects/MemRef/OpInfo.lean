module

public import Veir.IR.OpInfo
public import Veir.Verifier.Basic
public import Veir.Dialects.MemRef.Properties
meta import Veir.Meta.OpCode

/-!
# The `memref` dialect

A first, structural model of MLIR's `memref` dialect. It supports ranked
memrefs with a static shape and identity layout (see `MemRefType`), and the
core memory operations:

* `memref.alloc`   : allocate a fresh memref, `() -> memref<...>`
* `memref.dealloc` : free a memref, `(memref<...>) -> ()`
* `memref.load`    : read an element, `(memref<...>, index...) -> elt`
* `memref.store`   : write an element, `(elt, memref<...>, index...) -> ()`

Since only static shapes are modelled, `memref.alloc` takes no dynamic-size or
symbol operands; its optional `operandSegmentSizes` property, which MLIR always
prints, must therefore be `array<i32: 0, 0>`. Optional attributes such as
`alignment` or `nontemporal` are not yet supported. Executable semantics are
left for a follow-up.
-/

namespace Veir

public section

@[opcodes]
inductive MemRef where
| alloc
| dealloc
| load
| store
deriving Inhabited, Repr, Hashable, DecidableEq

@[expose, implicit_reducible, properties_of]
def MemRef.propertiesOf (op : MemRef) : Type :=
  match op with
  | .alloc => MemRefAllocProperties
  | _ => Unit

/-- Parse the properties of a `memref` operation. Only `memref.alloc` carries any. -/
def MemRef.fromAttrDict
    (op : MemRef) (attrDict : Std.HashMap ByteArray Attribute) :
    Except String (MemRef.propertiesOf op) :=
  match op with
  | .alloc => MemRefAllocProperties.fromAttrDict attrDict
  | .dealloc | .load | .store => expectNoProperties "memref" attrDict

def MemRef.toAttrDict
    (op : MemRef) (props : MemRef.propertiesOf op) :
    Std.HashMap ByteArray Attribute :=
  match op with
  | .alloc => props.toAttrDict
  | _ => Std.HashMap.emptyWithCapacity 0

/--
  The memory effects of `memref` operations, following MLIR: `alloc` allocates,
  `load` reads, and `store` writes. `dealloc` frees memory, which is modelled as
  a write since `MemoryEffects` has no separate `free` effect.
-/
@[get_effects]
def MemRef.getEffects
    (op : MemRef) (_props : MemRef.propertiesOf op) : MemoryEffects :=
  match op with
  | .alloc => .allocate
  | .dealloc => .write
  | .load => .read
  | .store => .write

def MemRef.isConstantLike (_op : MemRef) : Bool :=
  false

def MemRef.hasSSADominance (_op : MemRef) (_index : Nat) : Bool :=
  true

@[is_terminator]
def MemRef.isTerminator (_op : MemRef) : Bool :=
  false

#generate_dialect MemRef

instance : IsOpCode MemRef where
  fromName := MemRef.fromName
  name := MemRef.name
  propertiesOf := MemRef.propertiesOf
  fromAttrDict := MemRef.fromAttrDict
  toAttrDict := MemRef.toAttrDict

/-- Verify the local invariants of a `memref` operation. -/
def MemRef.verifyLocalInvariants {OpInfo : Type} [IsOpCode OpInfo]
    [HasDialect OpInfo MemRef] (opType : MemRef) (op : OperationPtr)
    (ctx : WfIRContext OpInfo) (opIn : op.InBounds ctx.raw) : Except String PUnit := do
  let instrName := String.fromUTF8! (MemRef.name opType)
  let operandType (i : Nat) := (op.getOperand! ctx.raw i).getType! ctx.raw
  let resultType (i : Nat) := (op.getResult i).getType! ctx.raw
  let numOperands := op.getNumOperands ctx.raw opIn
  match opType with
  | .alloc => do
    -- Memref types are always statically shaped, so there are no dynamic size operands.
    op.verifyPlainOpCounts ctx opIn 0 1
    let _ ← (resultType 0).verifyMemRefType s!"{instrName}: Expected result to be a memref"
    -- Both segments (dynamic sizes and symbols) must be empty.
    let props := op.getProperties! ctx.raw MemRef.alloc
    if let some sizes := props.operandSegmentSizes then
      let _ ← op.verifyOperandSegmentSizes ctx opIn sizes 2
  | .dealloc => do
    op.verifyPlainOpCounts ctx opIn 1 0
    let _ ← (operandType 0).verifyMemRefType s!"{instrName}: Expected operand 0 to be a memref"
  | .load => do
    if numOperands = 0 then
      throw s!"{instrName}: Expected a memref operand"
    let source ← (operandType 0).verifyMemRefType
      s!"{instrName}: Expected operand 0 to be a memref"
    op.verifyPlainOpCounts ctx opIn (1 + source.shape.size) 1
    op.verifyIndexOperands ctx 1 source.shape.size instrName
    if (resultType 0).val ≠ source.elementType then
      throw s!"{instrName}: Expected result type to match the memref element type"
  | .store => do
    if numOperands < 2 then
      throw s!"{instrName}: Expected a value and a memref operand"
    let dest ← (operandType 1).verifyMemRefType
      s!"{instrName}: Expected operand 1 to be a memref"
    op.verifyPlainOpCounts ctx opIn (2 + dest.shape.size) 0
    op.verifyIndexOperands ctx 2 dest.shape.size instrName
    if (operandType 0).val ≠ dest.elementType then
      throw s!"{instrName}: Expected value type to match the memref element type"

instance : HasOpInfo MemRef where
  verifyLocalInvariants := MemRef.verifyLocalInvariants
  getEffects := MemRef.getEffects
  isConstantLike := MemRef.isConstantLike
  hasSSADominance := MemRef.hasSSADominance
  isTerminator := MemRef.isTerminator

end

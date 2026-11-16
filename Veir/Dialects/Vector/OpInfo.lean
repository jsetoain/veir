module

public import Veir.IR.OpInfo
public import Veir.Verifier.Basic
meta import Veir.Meta.OpCode

namespace Veir

public section

/--
  Properties of the `vector.contract` operation.

  `vector.contract` performs a contraction (a generalized, dimension-labelled
  dot product / matrix multiplication) over its `lhs` and `rhs` vector operands,
  accumulating into `acc`. Its behaviour is governed by three attributes, which
  VeIR keeps in their parsed attribute form:

  * `indexingMaps` — an array of affine maps (one per operand: `lhs`, `rhs`,
    `acc`) describing how each operand's dimensions map onto the iteration
    space, exactly like `linalg.generic`.
  * `iteratorTypes` — an array describing, for each iteration-space dimension,
    whether it is a `parallel` or a `reduction` dimension.
  * `kind` — the combining kind (e.g. `add`, `mul`, `maxnumf`, ...) used to
    reduce along the reduction dimensions.
-/
structure VectorContractProperties where
  indexingMaps : Attribute
  iteratorTypes : Attribute
  kind : Attribute
deriving Inhabited, Repr, Hashable, DecidableEq

def VectorContractProperties.fromAttrDict
    (attrDict : Std.HashMap ByteArray Attribute) :
    Except String VectorContractProperties := do
  let some indexingMaps := attrDict["indexing_maps".toUTF8]?
    | throw "vector.contract: missing 'indexing_maps' property"
  let some iteratorTypes := attrDict["iterator_types".toUTF8]?
    | throw "vector.contract: missing 'iterator_types' property"
  let some kind := attrDict["kind".toUTF8]?
    | throw "vector.contract: missing 'kind' property"
  return { indexingMaps, iteratorTypes, kind }

def VectorContractProperties.toAttrDict
    (props : VectorContractProperties) :
    Std.HashMap ByteArray Attribute :=
  ((Std.HashMap.emptyWithCapacity 3)
    |>.insert "indexing_maps".toUTF8 props.indexingMaps)
    |>.insert "iterator_types".toUTF8 props.iteratorTypes
    |>.insert "kind".toUTF8 props.kind

/--
  Properties shared by the `vector.transfer_read` and `vector.transfer_write`
  operations.

  Both ops read/write a slice of a shaped value (an MLIR memref or ranked
  tensor; VeIR models the ranked-tensor case) into/from a vector. Their
  behaviour is governed by two attributes, which VeIR keeps in their parsed
  attribute form:

  * `permutationMap` — an affine map describing how the vector dimensions map
    onto the dimensions of the source (allowing broadcasts, transposes, and
    permutations). It is optional, defaulting to the minor-identity map.
  * `inBounds` — an optional array of booleans, one per vector dimension,
    marking the dimensions that are statically known to be within the bounds of
    the source. Out-of-bounds reads use the padding value; out-of-bounds writes
    are masked off.
-/
structure VectorTransferProperties where
  permutationMap : Option Attribute
  inBounds : Option Attribute
deriving Inhabited, Repr, Hashable, DecidableEq

def VectorTransferProperties.fromAttrDict
    (attrDict : Std.HashMap ByteArray Attribute) :
    Except String VectorTransferProperties :=
  return {
    permutationMap := attrDict["permutation_map".toUTF8]?
    inBounds := attrDict["in_bounds".toUTF8]?
  }

def VectorTransferProperties.toAttrDict
    (props : VectorTransferProperties) :
    Std.HashMap ByteArray Attribute := Id.run do
  let mut dict := Std.HashMap.emptyWithCapacity 2
  if let some permutationMap := props.permutationMap then
    dict := dict.insert "permutation_map".toUTF8 permutationMap
  if let some inBounds := props.inBounds then
    dict := dict.insert "in_bounds".toUTF8 inBounds
  dict

@[opcodes]
inductive Vector where
| contract
| transfer_read
| transfer_write
deriving Inhabited, Repr, Hashable, DecidableEq

@[expose, properties_of]
def Vector.propertiesOf (op : Vector) : Type :=
  match op with
  | .contract => VectorContractProperties
  | .transfer_read => VectorTransferProperties
  | .transfer_write => VectorTransferProperties

def Vector.fromAttrDict
    (op : Vector) (attrDict : Std.HashMap ByteArray Attribute) :
    Except String (Vector.propertiesOf op) :=
  match op with
  | .contract => VectorContractProperties.fromAttrDict attrDict
  | .transfer_read => VectorTransferProperties.fromAttrDict attrDict
  | .transfer_write => VectorTransferProperties.fromAttrDict attrDict

def Vector.toAttrDict
    (op : Vector) (props : Vector.propertiesOf op) :
    Std.HashMap ByteArray Attribute :=
  match op with
  | .contract => VectorContractProperties.toAttrDict props
  | .transfer_read => VectorTransferProperties.toAttrDict props
  | .transfer_write => VectorTransferProperties.toAttrDict props

/--
  Memory effects of a `vector` operation. `vector.contract` is pure, while the
  transfer operations touch memory: `transfer_read` reads from its source and
  `transfer_write` writes to it (as in MLIR, where they carry `MemRead` /
  `MemWrite` effects on the source operand).
-/
@[get_effects]
def Vector.getEffects
    (op : Vector) (_props : Vector.propertiesOf op) : MemoryEffects :=
  match op with
  | .contract => .none
  | .transfer_read => .read
  | .transfer_write => .write

def Vector.isConstantLike (_op : Vector) : Bool :=
  false

def Vector.hasSSADominance (_op : Vector) (_index : Nat) : Bool :=
  true

@[is_terminator]
def Vector.isTerminator (_op : Vector) : Bool :=
  false

#generate_dialect Vector

instance : IsOpCode Vector where
  fromName := Vector.fromName
  name := Vector.name
  propertiesOf := Vector.propertiesOf
  fromAttrDict := Vector.fromAttrDict
  toAttrDict := Vector.toAttrDict

/--
  Verify the local invariants of a `vector` operation.

  For `vector.contract` this checks, following MLIR's `vector::ContractionOp`
  verifier, that:
  * the op has exactly three operands (`lhs`, `rhs`, `acc`) and one result;
  * the `lhs` and `rhs` operands have vector type;
  * the `acc` operand and the single result have the same type (the result of a
    contraction is the accumulator's type, whether a vector or a scalar);
  * there are exactly three indexing maps, one per operand, when the
    `indexing_maps` attribute is given as an array.

  For `vector.transfer_read`, following MLIR's `vector::TransferReadOp`
  verifier, that:
  * the op has one result, which is a vector;
  * operand 0 (the `source`) is a shaped value (VeIR models the ranked-tensor
    case);
  * there is one `index` operand per source dimension;
  * the trailing `padding` operand is a scalar whose type matches the source's
    element type;
  * the result vector's element type matches the source's element type.

  For `vector.transfer_write`, following MLIR's `vector::TransferWriteOp`
  verifier, that:
  * operand 0 (the `vector` to store) has vector type;
  * operand 1 (the `source`) is a shaped value (ranked tensor);
  * there is one `index` operand per source dimension;
  * the stored vector's element type matches the source's element type;
  * on the tensor variant, the single result has the same type as the source.
-/
def Vector.verifyLocalInvariants {OpInfo : Type} [IsOpCode OpInfo]
    [HasDialect OpInfo Vector] (opType : Vector) (op : OperationPtr)
    (ctx : WfIRContext OpInfo) (opIn : op.InBounds ctx.raw) : Except String PUnit := do
  let instrName := String.fromUTF8! (Vector.name opType)
  let operandType (i : Nat) := (op.getOperand! ctx.raw i).getType! ctx.raw
  let resultType (i : Nat) := (op.getResult i).getType! ctx.raw
  let numOperands := op.getNumOperands ctx.raw opIn
  match opType with
  | .contract => do
    op.verifyPlainOpCounts ctx opIn 3 1
    let _ ← (operandType 0).verifyVectorType
      s!"{instrName}: Expected operand 0 (lhs) to be a vector"
    let _ ← (operandType 1).verifyVectorType
      s!"{instrName}: Expected operand 1 (rhs) to be a vector"
    -- The result type of a contraction is the accumulator type.
    op.verifyResultTypeMatches ctx (operandType 2)
      s!"{instrName}: Expected result type to match the accumulator (operand 2) type"
    -- Each operand must have an associated indexing map.
    let props := op.getProperties! ctx.raw Vector.contract
    match props.indexingMaps with
    | .arrayAttr maps =>
      if maps.value.size ≠ 3 then
        throw s!"{instrName}: Expected 3 indexing maps, got {maps.value.size}"
    | _ => pure ()
  | .transfer_read => do
    op.verifyNonOperandCounts ctx opIn 1 0 0
    -- Operand 0 is the shaped source; VeIR models the ranked-tensor case.
    let source ← (operandType 0).verifyTensorType
      s!"{instrName}: Expected operand 0 (source) to be a shaped (tensor) type"
    -- Layout: source, one index per source dimension, then the padding scalar.
    let rank := source.shape.size
    if numOperands < rank + 2 then
      throw s!"{instrName}: Expected at least {rank + 2} operands (source, {rank} indices, padding)"
    op.verifyIndexOperands ctx 1 rank instrName
    -- The padding operand must match the source's element type.
    if (operandType (1 + rank)).val ≠ source.elementType then
      throw s!"{instrName}: Expected padding type to match the source element type"
    -- The result is a vector whose element type matches the source.
    let result ← (resultType 0).verifyVectorType
      s!"{instrName}: Expected result to be a vector"
    if result.elementType ≠ source.elementType then
      throw s!"{instrName}: Expected result element type to match the source element type"
  | .transfer_write => do
    if numOperands < 2 then
      throw s!"{instrName}: Expected at least a vector and a source operand"
    -- Operand 0 is the vector to store; operand 1 is the shaped source.
    let vector ← (operandType 0).verifyVectorType
      s!"{instrName}: Expected operand 0 to be a vector"
    let source ← (operandType 1).verifyTensorType
      s!"{instrName}: Expected operand 1 (source) to be a shaped (tensor) type"
    -- Layout: vector, source, one index per source dimension.
    let rank := source.shape.size
    if numOperands < rank + 2 then
      throw s!"{instrName}: Expected at least {rank + 2} operands (vector, source, {rank} indices)"
    op.verifyIndexOperands ctx 2 rank instrName
    if vector.elementType ≠ source.elementType then
      throw s!"{instrName}: Expected vector element type to match the source element type"
    -- The tensor variant returns the updated tensor; the memref variant returns
    -- nothing. Allow either, but when a result is present it must match the
    -- source type.
    let numResults := op.getNumResults ctx.raw opIn
    if numResults = 1 then
      op.verifyResultTypeMatches ctx (operandType 1)
        s!"{instrName}: Expected result type to match the source (operand 1) type"
    else if numResults ≠ 0 then
      throw s!"{instrName}: Expected 0 or 1 result(s), got {numResults}"

instance : HasOpInfo Vector where
  verifyLocalInvariants := Vector.verifyLocalInvariants
  getEffects := Vector.getEffects
  isConstantLike := Vector.isConstantLike
  hasSSADominance := Vector.hasSSADominance
  isTerminator := Vector.isTerminator

end

end Veir

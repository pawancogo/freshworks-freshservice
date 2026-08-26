# ADR-1: Strict data type validation for field validation expressions

## Status

Accepted

## Date

2026-01-21

## Context

Customers configure **field validation expressions** (for example custom validation constraints) that must be **computable** at runtime: operands must type-check against operators and the declared return type.

Without operand-level type information, evalserv can only perform weak or purely syntactic checks, which allows expressions that parse but fail unpredictably on submit or produce misleading validation results.

We need a clear contract so that only expressions that are valid **for the actual form fields** they reference are accepted when authors save configuration.

## Decision

We will pass **`operand_data_types`** on validate (and related) requests to Formserv: a map of placeholder / operand keys to their resolved **Formserv data types**.

Formserv (evalserv) will use `operand_data_types` together with `return_type` to validate that the expression is type-consistent and computable for those operands.

Mapping from ITILDesk / catalog field representations to evalserv types remains our responsibility (for example via `corresponding_evalserv_type` and shared type tables); the API and services must gather all referenced field types and send the resolved map, not raw UI types.

## Consequences

### Positive

- Only **type-valid**, computable expressions are accepted for the configured fields.
- Failures surface at **authoring time** (validate API) rather than only at request placement or obscure evalserv runtime errors.
- Evalserv validation stays aligned with **evaluate** behaviour when the same operand typing is supplied.

### Negative

- We must **fetch or derive all operand field types**, resolve them to evalserv data types, and keep that mapping in sync when field types or shared fields change.
- Slightly larger validate payloads and more server-side work per validation request.
- Any new field or type needs a defined mapping into evalserv types or validation will reject valid-looking expressions.

## Implementation notes

- `operand_data_types` is built in `ExpressionEvaluationController` only when `options.field_details.type` is present (strict catalog field-validation path). Other validate calls skip `EvalservOperandDataTypesBuilder` and continue to use evalserv `type=weak` with default `cast_operand_types` where applicable.
- See `EvalservOperandDataTypesBuilder`, `ExpressionEvaluationService#get_endpoint_url`, and `assign_cast_operand_types_to_service_params`.

/**
 * Mirage endpoints for formula field expression evaluation
 * Used by fs-form-serv to evaluate formula expressions in real-time
 */

export default function expressionEvaluationRoutes(server) {
	// Formula field evaluation endpoint
	server.post('/api/_/ws/:workspaceId/expression-evaluation/evaluate', (schema, request) => {
		const payload = JSON.parse(request.requestBody);
		const expression = payload.expr;
		const operands = payload.operand_values || {};
		
		let result = null;
		
		// Helper to substitute operand values in expression and evaluate
		const evaluateExpression = (expr) => {
			if (!expr) return null;
			
			let evalExpr = expr;
			// Replace {{field_name}} with actual values
			for (const [key, value] of Object.entries(operands)) {
				if (value === null || value === '') return null;
				const regex = new RegExp(`\\{\\{${key}\\}\\}`, 'g');
				evalExpr = evalExpr.replace(regex, value);
			}
			
			// Try to evaluate math expression
			try {
				// Only evaluate if it looks like a math expression (numbers and operators)
				if (/^[\d\s+\-*/().]+$/.test(evalExpr)) {
					// eslint-disable-next-line no-eval
					result = eval(evalExpr);
				}
			} catch (e) {
				// If evaluation fails, fall back to simple logic
			}
			
			return result;
		};
		
		// Handle addDays - date arithmetic
		if (expression && expression.includes('addDays')) {
			// Extract the date field and days to add from expression like: addDays({{date_field}}, 7)
			const dateValue = Object.values(operands)[0];
			const daysMatch = expression.match(/addDays\([^,]+,\s*(\d+)\)/);
			const daysToAdd = daysMatch ? parseInt(daysMatch[1]) : 0;
			
			if (dateValue) {
				let date;
				
				// Try to parse different date formats
				if (typeof dateValue === 'string') {
					if (dateValue.includes('-')) {
						// YYYY-MM-DD format
						const [year, month, day] = dateValue.split('-').map(Number);
						date = new Date(Date.UTC(year, month - 1, day));
					} else if (dateValue.includes('/')) {
						// MM/DD/YYYY or DD/MM/YYYY format - assume MM/DD/YYYY (US format)
						const parts = dateValue.split('/');
						const month = parseInt(parts[0]);
						const day = parseInt(parts[1]);
						const year = parseInt(parts[2]);
						date = new Date(Date.UTC(year, month - 1, day));
					} else {
						// Try native Date parsing
						date = new Date(dateValue);
					}
				} else if (dateValue instanceof Date) {
					date = dateValue;
				} else {
					// Try to parse as timestamp
					date = new Date(dateValue);
				}
				
				if (date && !isNaN(date.getTime())) {
					date.setUTCDate(date.getUTCDate() + daysToAdd);
					// Return YYYY-MM-DD format
					const resultYear = date.getUTCFullYear();
					const resultMonth = String(date.getUTCMonth() + 1).padStart(2, '0');
					const resultDay = String(date.getUTCDate()).padStart(2, '0');
					result = `${resultYear}-${resultMonth}-${resultDay}`;
				}
			}
		}
		// Handle not/negation for booleans
		else if (expression && expression.includes('not(')) {
			const boolValue = Object.values(operands)[0];
			// Convert to boolean - handle various truthy representations
			const boolResult = boolValue === true || boolValue === 'true' || boolValue === 1 || boolValue === 'on' || boolValue === '1';
			// Return string representation of negated boolean
			result = !boolResult ? 'true' : 'false';
		}
		// Handle if(condition, trueValue, falseValue) formula
		else if (expression && expression.match(/^if\s*\(/)) {
			// Extract the condition field from if({{field}}, trueVal, falseVal)
			const ifMatch = expression.match(/if\s*\(\s*\{\{(\w+)\}\}\s*,\s*([^,]+)\s*,\s*([^)]+)\s*\)/);
			if (ifMatch) {
				const conditionField = ifMatch[1];
				const trueValue = ifMatch[2].trim().replace(/^['"]|['"]$/g, '');
				const falseValue = ifMatch[3].trim().replace(/^['"]|['"]$/g, '');
				
				const conditionValue = operands[conditionField];
				// Convert to boolean - handle various truthy representations
				const isTruthy = conditionValue === true || conditionValue === 'true' || conditionValue === 1 || 
					conditionValue === 'on' || conditionValue === '1' || 
					(typeof conditionValue === 'string' && conditionValue.length > 0 && conditionValue !== 'false' && conditionValue !== '0');
				
				result = isTruthy ? trueValue : falseValue;
			}
		}
		// Handle concat - parse expression and substitute values in order
		else if (expression && expression.includes('concat')) {
			// Extract the arguments from concat(...) 
			const concatMatch = expression.match(/concat\((.+)\)/);
			if (concatMatch) {
				const argsString = concatMatch[1];
				// Split by comma, but handle quoted strings properly
				const args = [];
				let current = '';
				let inQuote = false;
				let depth = 0;
				
				for (let i = 0; i < argsString.length; i++) {
					const char = argsString[i];
					if (char === "'" && argsString[i-1] !== '\\') {
						inQuote = !inQuote;
						current += char;
					} else if (char === '(' && !inQuote) {
						depth++;
						current += char;
					} else if (char === ')' && !inQuote) {
						depth--;
						current += char;
					} else if (char === ',' && !inQuote && depth === 0) {
						args.push(current.trim());
						current = '';
					} else {
						current += char;
					}
				}
				if (current.trim()) {
					args.push(current.trim());
				}
				
				// Process each argument - substitute placeholders or use static strings
				const resultParts = [];
				let hasNullOperand = false;
				
				for (const arg of args) {
					if (arg.startsWith("'") && arg.endsWith("'")) {
						// Static string - remove quotes
						resultParts.push(arg.slice(1, -1));
					} else if (arg.startsWith('{{') && arg.endsWith('}}')) {
						// Placeholder - get value from operands
						const fieldName = arg.slice(2, -2);
						const value = operands[fieldName];
						if (value === null || value === undefined || value === '') {
							hasNullOperand = true;
							break;
						}
						resultParts.push(value);
					} else {
						// Try to find matching operand by checking if arg contains a placeholder
						const placeholderMatch = arg.match(/\{\{(\w+)\}\}/);
						if (placeholderMatch) {
							const fieldName = placeholderMatch[1];
							const value = operands[fieldName];
							if (value === null || value === undefined || value === '') {
								hasNullOperand = true;
								break;
							}
							resultParts.push(value);
						}
					}
				}
				
				result = hasNullOperand ? null : resultParts.join('');
			}
		}
		// Handle multiplication/addition - try to evaluate the actual expression
		else if (expression && (expression.includes('*') || expression.includes('+'))) {
			result = evaluateExpression(expression);
			
			// Fallback: if expression eval failed, do simple multiplication/addition
			if (result === null) {
				const values = Object.values(operands).filter(v => v !== null && v !== '');
				if (values.length > 0) {
					if (expression.includes('*')) {
						result = values.reduce((acc, val) => acc * parseFloat(val), 1);
					} else {
						result = values.reduce((acc, val) => acc + parseFloat(val), 0);
					}
				}
			}
		}
		
		return { result };
	});
}


/* eslint-disable no-undef*/
const fs = require('fs');
const path = require('path');
const { execSync } = require('child_process');

// Function to convert the component path to the invocation format
// Eg: ui-components/empty-yield => UiComponents::EmptyYield
const convertComponentPathToInvocationFormat = (str) => {
	return str
		.split('/')
		.map((part) => part.charAt(0).toUpperCase() + part.slice(1))
		.join('::')
		.replace(/-([a-z])/g, (g) => g[1].toUpperCase());
};

// Function to convert component invocation format to file path
const convertInvocationFormatToComponentPath = (invocationFormat) => {
	// Split the invocation format by '::' to get the component path parts
	const parts = invocationFormat.split('::');

	// Convert each part of the array from camelCase to kebab-case by:
	// 1. Replacing each lowercase-uppercase letter pair with the lowercase letter followed by a hyphen and the uppercase letter.
	// 2. Converting the entire string to lowercase.
	// 3. Joining all parts with a forward slash ('/') to form a single string.
	return parts
		.map((part) => part.replace(/([a-z])([A-Z])/g, '$1-$2').toLowerCase())
		.join('/');
};

// Function to search for a component invocation in all template files under a directory
const searchForComponentInvocation = ({
	dir,
	componentInvocation,
	ignoreFilePattern,
	maxResults = 2,
	matchingFiles = [],
}) => {
	const files = fs.readdirSync(dir);
	const regex = new RegExp(`<${componentInvocation}(\\s|/|>)`, 'g');

	for (const file of files) {
		const filePath = path.join(dir, file);
		const stat = fs.statSync(filePath);

		if (stat.isDirectory()) {
			searchForComponentInvocation({
				dir: filePath,
				componentInvocation,
				ignoreFilePattern,
				maxResults,
				matchingFiles,
			});
		} else if (stat.isFile() && !file.endsWith(ignoreFilePattern)) {
			const content = fs.readFileSync(filePath, 'utf8');
			if (regex.test(content)) {
				matchingFiles.push(filePath);
				if (matchingFiles.length >= maxResults) {
					break;
				}
			}
		}

		if (matchingFiles.length >= maxResults) {
			break;
		}
	}

	return matchingFiles.map((file) => path.dirname(file));
};

// Function to read a file safely
const readFileSafe = (filePath) => {
	try {
		return fs.readFileSync(filePath, 'utf8');
	} catch (err) {
		return '';
	}
};

// Function to check if a file is executable
const _isExecutable = (filePath) => {
	try {
		const stats = fs.statSync(filePath);
		return (stats.mode & 0o111) !== 0; // Check if any execute bit is set
	} catch (err) {
		return false;
	}
};

// Function to fetch a secret from Freshworks Secrets Service using fw-secrets-util CLI
const fetchSecretFromFwSS = (secretName) => {
	const scriptPath = path.join(__dirname, 'fetch-secret.sh');

	if (!_isExecutable(scriptPath)) {
		fs.chmodSync(scriptPath, '755');
	}

	try {
		const output = execSync(`${scriptPath} ${secretName}`).toString();
		return output.trim();
	} catch (error) {
		console.error(error.stdout.toString().trim());
		process.exit(1);
	}
};

const retrieveRelativePath = (filePath) => {
	return filePath.replace(process.cwd(), '');
};

// Ensure the directory structure exists for a given file path and create directories if they don't exist
const ensureDirectoryExistence = (filePath) => {
	const dirname = path.dirname(filePath);
	if (fs.existsSync(dirname)) {
		return true;
	}
	ensureDirectoryExistence(dirname);
	fs.mkdirSync(dirname);
};

// Function to fetch components called from a Handlebars template file
const fetchChildComponentsCalled = (templateFilePath) => {
	// Read the template file content
	const templateContent = fs.readFileSync(templateFilePath, 'utf8');

	// Regular expression to match component names with '::'
	const componentRegex = /<([A-Za-z0-9]+::[A-Za-z0-9:]+)/g;

	// Find all matches
	const matches = templateContent.match(componentRegex);

	// Extract component names from matches
	const components = matches
		? matches
				.map((match) => {
					const componentMatch = match.match(/<([A-Za-z0-9]+::[A-Za-z0-9:]+)/);
					return componentMatch ? componentMatch[1] : null;
				})
				.filter(Boolean)
		: [];
	
	// Remove duplicates
	const uniqueComponents = [...new Set(components)];

	return uniqueComponents.map((component) =>
		convertInvocationFormatToComponentPath(component)
	);
};

// Function to find and categorize imports in the component
const findAndCategorizeImports = (componentFilePath) => {
	// Read the component file content
	const componentContent = readFileSafe(componentFilePath) || '';

	// Regular expression to match import statements
	const importRegex = /import\s+.*\s+from\s+['"]([^'"]+)['"]/g;

	// Find all matches
	let matches = [...componentContent.matchAll(importRegex)];

	// Initialize categories
	const categories = {
		constants: [],
		utils: [],
		classes: [],
		others: [],
	};

	// Categorize imports based on their paths or names
	matches.forEach((match) => {
		let importPath = match[1] + '.js';
		if (importPath.startsWith('freshservice')) {
			importPath = importPath.replace('freshservice/', '');
			const importType = importPath.split('/')[0];
			switch (importType) {
				case 'constants':
					categories.constants.push(importPath);
					break;
				case 'utils':
					categories.utils.push(importPath);
					break;
				case 'Class':
					categories.classes.push(importPath);
					break;
				default:
					categories.others.push(importPath);
					break;
			}
		}
	});

	return categories;
};

// Function to find all models available in the models directory
const findModelsAvailable = (modelsDir) => {
	const getAllModelFiles = (dirPath, arrayOfFiles = []) => {
		const files = fs.readdirSync(dirPath);

		files.forEach((file) => {
			const filePath = path.join(dirPath, file);
			if (fs.statSync(filePath).isDirectory()) {
				arrayOfFiles = getAllModelFiles(filePath, arrayOfFiles);
			} else if (file.endsWith('.js')) {
				arrayOfFiles.push(filePath);
			}
		});

		return arrayOfFiles;
	};

	const getModelNames = (modelFiles) => {
		return modelFiles.map((file) => {
			const relativePath = path.relative(modelsDir, file);
			return relativePath.replace(/\.js$/, '');
		});
	};

	const modelFiles = getAllModelFiles(modelsDir);
	const modelNames = getModelNames(modelFiles);

	return modelNames;
};

module.exports = {
	searchForComponentInvocation,
	convertComponentPathToInvocationFormat,
	readFileSafe,
	fetchSecretFromFwSS,
	retrieveRelativePath,
	ensureDirectoryExistence,
	fetchChildComponentsCalled,
	findAndCategorizeImports,
	findModelsAvailable,
};

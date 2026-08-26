/* eslint-disable no-undef */
// Usage: node scripts/AI/generate-story-multi.js (from frontend directory)
const path = require('path');
const fs = require('fs');
const { exec } = require('child_process');

// List of components to generate stories for
let components = [
	// eg: 'app-components/feedback-widget'
];

// Parse command-line arguments
const componentsPassedAsArg = process.argv.slice(2);

// concat command-line arguments
components = [...components, ...componentsPassedAsArg];

// Function to execute generate-story.js for a given component
const runGenerateStory = (componentPath) => {
	const scriptPath = path.join(__dirname, 'generate-story.js');
	const command = `node ${scriptPath} ${componentPath}`;
	const storyFilePath = path.join(
		__dirname,
		`../../app/components/${componentPath}/${componentPath
			.split('/')
			.pop()}.stories.js`
	);

	// Check if the story file already exists
	if (fs.existsSync(storyFilePath)) {
		console.log(
			`Story file already exists for component ${componentPath}. Skipping...`
		);
		return;
	}

	exec(command, (error, stdout) => {
		if (error) {
			console.error(`Error executing generate-story.js for component ${componentPath}:`,error);
			return;
		}
		console.log(`${componentPath}:`, stdout);
	});
};

// Function to execute generate-story.js for components in batches with a delay
const executeInBatches = (components, batchSize, delay) => {
	let index = 0;

	const executeBatch = () => {
		const batch = components.slice(index, index + batchSize);
		batch.forEach((component) => {
			runGenerateStory(component);
		});
		index += batchSize;
		if (index < components.length) {
			setTimeout(executeBatch, delay);
		}
	};

	executeBatch();
};

// Execute generate-story.js for each component in batches of 10 with a 30-second delay
executeInBatches(components, 10, 30000);

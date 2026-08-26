/* eslint-disable no-undef */
// Sample Usage: node scripts/AI/generate-story.js ui-components/switch-with-description (from frontend directory)

// Imports
const fs = require('fs');
const path = require('path');
const { makeApiRequest, addMessageToChatPayload } = require('../utils/cloudverse-api');
const {
    searchForComponentInvocation,
    convertComponentPathToInvocationFormat,
    readFileSafe,
    retrieveRelativePath,
    fetchChildComponentsCalled,
    findAndCategorizeImports,
    findModelsAvailable
} = require('../utils/common-helpers');
const additionalContextFiles = require('../../.storybook/assets/story-ai-additional-context-files');

// File paths
const componentPath = process.argv[2]; // Get the component name from the command-line arguments
const componentNestingPath = 'app/components';
const modelsDir = 'app/models';
const componentName = componentPath?.split('/').pop();
const sampleStoryFilePath = path.join(__dirname, '../../.storybook/assets/sample.stories.js');
const promptFilePath = path.join(__dirname, '../../.storybook/assets/generate-story-prompt.txt');
const componentFilePath = path.join(__dirname, `../../${componentNestingPath}/${componentPath}/component.js`);
const templateFilePath = path.join(__dirname, `../../${componentNestingPath}/${componentPath}/template.hbs`);
const newStoryFilePath = path.join(__dirname, `../../${componentNestingPath}/${componentPath}/${componentName}.stories.js`);
const modelsDirPath = path.join(__dirname, '../../', modelsDir);

// Fetch child components and imports
const childrenCalled = fetchChildComponentsCalled(templateFilePath);
const importsCalled = findAndCategorizeImports(componentFilePath);

// Read the contents of the files
const sampleStoryFileContent = fs.readFileSync(sampleStoryFilePath, 'utf8');
const componentFileContent = readFileSafe(componentFilePath);
const templateFileContent = readFileSafe(templateFilePath);
let promptContent = fs.readFileSync(promptFilePath, 'utf8');

// Replace placeholders in the prompt content
promptContent = promptContent.replace(/\${componentPath}/g, componentPath);

// Validations
validateInputs(componentPath, componentFileContent, templateFileContent);

const LLM_CONFIG = {
  model: "Azure-GPT-4o", // model name
  stream: false, // do not stream the response
  max_tokens: Infinity, // maximum output token length
  temperature: 0, // reduces randomness
  top_p: 0, // reduces randomness
};

// Search for the sample invocation
const componentInvocation = convertComponentPathToInvocationFormat(componentPath);
const frontendAppDir = path.join(__dirname, '../../app');
const invocationFilePaths = searchForComponentInvocation({
    dir: frontendAppDir,
    componentInvocation,
    ignoreFilePattern: '.stories.js'
});

// Additional contexts
const additionalContextFilePaths = additionalContextFiles.map(filePath => path.join(__dirname, '../../', filePath));

// Prepare payload data
let data = preparePayloadData(promptContent, sampleStoryFileContent, componentFileContent, templateFileContent, modelsDirPath);

// Add the imports called to the prompt
addImportsToPayload(data, importsCalled);

// Add the invocation files to the prompt
addInvocationsToPayload(data, invocationFilePaths, componentName);

// Add the additional context files to the prompt
addAdditionalContextsToPayload(data, additionalContextFilePaths, additionalContextFiles);

// Add the child components called to the prompt
addChildComponentsToPayload(data, childrenCalled, componentName);

// Log the details
logDetails();

// Make the API request using the utility module
makeApiRequest(JSON.stringify(data))
.then(response => {
    // Extract the content from the LLM response
    const storyContent = response.choices[0].message.content;
    fs.writeFileSync(newStoryFilePath, storyContent, 'utf8');
    console.log('Storybook file generated - ', retrieveRelativePath(newStoryFilePath));
})
.catch(error => {
    console.error(error);
});

// Function to validate inputs
function validateInputs(componentPath, componentFileContent, templateFileContent) {
    if (!componentPath) {
        throw new Error('Please provide the component path as an argument. (eg: node scripts/generate-story.js ui-components/switch-with-description)');
    }
    if (!componentFileContent && !templateFileContent) {
        throw new Error(`Component file or template file not found for ${componentPath}. Please make sure the component exists.`);
    }
}

// Function to log details
function logDetails() {
    console.log('imports sent to LLM',importsCalled);
    console.log('child components sent to LLM',childrenCalled);
    console.log('Sample invocation files sent to LLM:', invocationFilePaths.map(filePath => retrieveRelativePath(filePath)));
    console.log('Additional context files sent to LLM (picked from frontend/.storybook/assets/story-ai-additional-context-files.js):', additionalContextFiles.map(filePath => retrieveRelativePath(filePath)));
}

// Function to prepare payload data
function preparePayloadData(promptContent, sampleStoryFileContent, componentFileContent, templateFileContent, modelsDirPath) {
    let data = {
      ...LLM_CONFIG,
      messages: [] // contains the prompt as an array of messages
    };

    const initialPromptMessages = [
        {
            content: 'You are an AI assistant that helps developers generate a storybook file from given prompt and contexts.',
            role: 'system',
        },
        {
            content: `${promptContent}`,
        },
        {
            content: `
                // sample story file starts here
                ${sampleStoryFileContent}
                // sample story file ends here
            `,
        },
        {
            content: `
                // ${componentPath}/component.js file starts here
                ${componentFileContent}
                // ${componentPath}/component.js file ends here
            `,
        },
        {
            content: `
                // ${componentPath}/template.hbs file starts here
                ${templateFileContent}
                // ${componentPath}/template.hbs file ends here
            `,
        },
        {
            content: `
                // Available model names in the project starts here
                ${findModelsAvailable(modelsDirPath)}
                // Available model names in the project ends here
            `
        }
    ];

    initialPromptMessages.forEach(message => {
        addMessageToChatPayload(data, message.content, message.role);
    });

    return data;
}

// Function to add imports to payload
function addImportsToPayload(data, importsCalled) {
    Object.keys(importsCalled).forEach(type => {
        importsCalled[type].forEach(filePath => {
            const fileContent = readFileSafe(path.join(__dirname, '../../app', filePath));
            fileContent && addMessageToChatPayload(data,
                `
                    // imported ${type} file - ${filePath} starts here
                    ${fileContent}
                    // imported ${type} file - ${filePath} ends here
                `
            );
        });
    });
}

// Function to add invocations to payload
function addInvocationsToPayload(data, invocationFilePaths, componentName) {
    invocationFilePaths.forEach((filePath, index) => {
        const templateFileContent = readFileSafe(filePath + '/template.hbs');
        const componentFileContent = readFileSafe(filePath + '/component.js');
        (templateFileContent || componentFileContent) && addMessageToChatPayload(data,
            `
                // sample invocation component ${index + 1} starts here (a component that uses ${componentName})
                // component.js file
                ${componentFileContent}

                // template.hbs file
                ${templateFileContent}
                // sample invocation component ${index + 1} ends here
            `
        );
    });
}

// Function to add additional contexts to payload
function addAdditionalContextsToPayload(data, additionalContextFilePaths, additionalContextFiles) {
    additionalContextFilePaths.forEach((filePath, index) => {
        const fileContent = readFileSafe(filePath);
        fileContent && addMessageToChatPayload(data,
            `
                // additional context file: ${additionalContextFiles[index]} starts here
                ${fileContent}
                // additional context file: ${additionalContextFiles[index]} ends here
            `
        );
    });
}

// Function to add child components to payload
function addChildComponentsToPayload(data, childrenCalled, componentName) {
    childrenCalled.forEach(filePath => {
        const invocation = convertComponentPathToInvocationFormat(filePath);
        filePath = path.join(__dirname, '../../app/components/', filePath);
        const componentFileContent = readFileSafe(filePath + '/component.js');
        const templateFileContent = readFileSafe(filePath + '/template.hbs');
        const storyFileContent = readFileSafe(`${filePath}/${filePath.split('/').pop()}.stories.js`);
        (templateFileContent || componentFileContent) && addMessageToChatPayload(data,
            `
                // child component ${invocation} starts here (a component that is used in ${componentName})
                // component.js file
                ${componentFileContent || 'no component file found'}

                // template.hbs file
                ${templateFileContent || 'no template file found'}

                // story file
                ${storyFileContent || 'no story file found'}

                // child component ${invocation} ends here
            `
        );
    });
}
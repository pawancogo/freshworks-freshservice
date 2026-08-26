# frontend

This README outlines the details of collaborating on this Ember application.
A short introduction of this app could easily go here.

## Compatibility
* Ember.js v3.28.12
* Ember CLI v3.28.6
* Node.js v16.20.2

## Prerequisites

You will need the following things properly installed on your computer.

* [Git](https://git-scm.com/)
* [Node.js](https://nodejs.org/) (with npm)
* [Ember CLI](https://ember-cli.com/)
* [Google Chrome](https://google.com/chrome/)

## Installation

* `git clone <repository-url>` this repository
* `cd frontend`
* `npm install`

## Running / Development

* `ember serve`
* Visit your app at [http://localhost:4200](http://localhost:4200).
* Visit your tests at [http://localhost:4200/tests](http://localhost:4200/tests).
* 🏷️ FROALA EDITOR : Since the Froala editor key is required for local development and we cannot keep the key in the codebase, we use the following strategy : 
  * There will be a new file called `frontend/config/local.js` which will contain the `dummy` key, which has to be replaced with the actual key when using the app.
  * This key to be acquired from the FWSS (Freshworks Secrets Service) vault with the help of any SRE / T&D team member.
  * ```
	'use strict';

	exports.config = {
		'ember-froala-editor': {
			key: 'dummy'
		}
	};
	```
  * All developers are expected not to push this `frontend/config/local.js` file with key present !!
  * In stacks & CIs, the key will be passed as an environment variable `FROALA_EDITOR_KEY` and the same will be used in the `frontend/config/environment.js` file, skipping the local.js file.

### Code Generators

Make use of the many generators for code, try `ember help generate` for more details

### Running Tests

* `ember test`
* `ember test --server`

### Linting

* `npm run lint:hbs`
* `npm run lint:js`
* `npm run lint:js -- --fix`

### Building

* `ember build` (development)
* `ember build --environment production` (production)

### Deploying

Specify what it takes to deploy your app.

## Further Reading / Useful Links

* [ember.js](https://emberjs.com/)
* [ember-cli](https://ember-cli.com/)
* Development Browser Extensions
  * [ember inspector for chrome](https://chrome.google.com/webstore/detail/ember-inspector/bmdblncegkenkacieihfhpjfppoconhi)
  * [ember inspector for firefox](https://addons.mozilla.org/en-US/firefox/addon/ember-inspector/)

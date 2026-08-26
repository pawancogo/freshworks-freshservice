import { helper } from '@ember/component/helper';
import DOMPurify from 'dompurify';

/*
* This function is used to update anchor tags with target = "_blank" the HTML content.
* @param {string} string - The string to be sanitized.
* @returns {string} - The updated string.
* NOTE: make sure that the string passed is html safe.
*/
export function AnchorTagOpenInNewPage(params) {
	const [htmlString = ''] = params;
	const sanitizedHtml = DOMPurify.sanitize(htmlString);

	// Create a temporary DOM element to parse the HTML string
	const div = document.createElement('div');

  div.innerHTML = sanitizedHtml;

  // Find all anchor tags within the temporary DOM
  const anchorTags = div.querySelectorAll('a');

  // Iterate through each anchor tag and add/update the target attribute
  anchorTags.forEach(anchor => {
    anchor.target = '_blank';
    anchor.rel = 'noopener noreferrer'; // Add rel="noopener noreferrer" for security
  });

  // Return the modified HTML string
  return div.innerHTML;
}

export default helper(AnchorTagOpenInNewPage);

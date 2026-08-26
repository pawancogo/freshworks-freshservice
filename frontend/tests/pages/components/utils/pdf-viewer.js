const base64Pdf = `JVBERi0xLjcKJb/3ov4KMSAwIG9iago8PCAvVHlwZSAvT2JqU3RtIC9MZW5ndGggMzU1IC9GaWx0ZXIgL0Z
                   sYXRlRGVjb2RlIC9OIDggL0ZpcnN0IDQ0ID4+CnN0cmVhbQp4nN1Sy27CMBC89yvmCAdwbAgkFYoEpHCgrV
                   BCValVD27iokhgo9ip4O9rJ6Q50C/oxcruzs5jFQYPI4wDjBEG8EH9ABOMpmNM4YcebDWiCDGZsrvZDOSRy
                   z16Qg5e0j7Ilu+FtvseEpDd5SRAltzwg9ojimr8UlXSgIFsilzj3So47KR+P9qdhua68aTymBuBXnzPPOZ7
                   jDLq2Ze+OcFS5VUmSvS2+ZdR6qCRxpt+pyaNkEaDeo2ndamqE+pRChKL7yITyXoBYqtdyaU+8VLI7NI6afB
                   RZG2IvOALdbaeHZcf+kOGYEyHIXPGt27PtNEToVVVZjaEk3o4m3VqXAZXrdOpvWXjJg3sQd2nU1hZszVi5Q
                   587bpBd5TbXPRf5Vo8gTyr8sgP7bTTIBkH/Qu4nNv+DbwFci1qA2RXHIUeJOrIpcXJTOWF/XXJayHnUhddI
                   60+Tc3lGH+Jaw7L+QNsI9sZZW5kc3RyZWFtCmVuZG9iagoxMCAwIG9iago8PCAvRmlsdGVyIC9GbGF0ZURl
                   Y29kZSAvTGVuZ3RoIDI2OCA+PgpzdHJlYW0KeJy11rtKBFEMBuD+PEXKGcF/czu3VtAFO3XAQiyEXcdtxN1
                   9f3AHQRFELMxJEUjzkQMJ2ScGL6+10okp9wyl5oKudNim+7P0mi6mtFrfVZqPiWmJw7wU2lfhdp1WV0LqND
                   0n7RVVqRaDK02b9DDQ+EjTdbqc0k3a/5H8pH4hLKMFE9wgPZQojZGDiazoUYQxqlPRDKsfxPSyO9JuPLfhS
                   G9Pow3zKDxsRx9I/pu3euK/6UF/mJcUTJx6kWDCFdljCXH0WMJbhQUTuS8plDCFBBPsyLGE1YLY7WXeYbGC
                   CmLnTruDg4lS4MGENbRgQgSaQwlphhJM5AIOJrRF31fCHH5fGVR/2OTv7xsj6mVuZHN0cmVhbQplbmRvYmo
                   KMTEgMCBvYmoKPDwgL0ZpbHRlciAvRmxhdGVEZWNvZGUgL0xlbmd0aCAxNzcgPj4Kc3RyZWFtCnictc87C8
                   JAEATgfn/FlneCm7u9dyuoYKceWIiFYIxpxCT/HyQIPhqx8Ga6aT6mA0VqTIw+oUKXHDFGqykx9jXsJnCFW
                   YZquQ3YDKBwbN+MQ3wNmyVUC41sMZ+BU6DAGLwhy5hPsBcoD5hXMM+whu5H8kl9IYyjWJhQkXQqSvioyBUm
                   HFMqRRhFwaJnRyY8iHxpB2zl1IgBb0dpRCO1ErW0AvnPuvGWwgf+/u8ObGaWLWVuZHN0cmVhbQplbmRvYmo
                   KMTIgMCBvYmoKPDwgL1R5cGUgL1hSZWYgL0xlbmd0aCAzOCAvRmlsdGVyIC9GbGF0ZURlY29kZSAvRGVjb2
                   RlUGFybXMgPDwgL0NvbHVtbnMgNCAvUHJlZGljdG9yIDEyID4+IC9XIFsgMSAyIDEgXSAvSW5mbyA0IDAgU
                   iAvUm9vdCAyIDAgUiAvU2l6ZSAxMyAvSUQgWzwyZmQzYTUzMGFkOTlhZDdmYzVlNTBhZGNmMjAwZDU0Nj48
                   NGUxMzMyMmE3MTJiMmFhMDcwZTA5ZTVjNjU0YTJiOWQ+XSA+PgpzdHJlYW0KeJxjYgACJkYGfhDxiYEJyGM
                   kQPxnvPqTiYEpBKiY8ScDAGCXBUMKZW5kc3RyZWFtCmVuZG9iagpzdGFydHhyZWYKMTA1OQolJUVPRgo=`;

const getMostVisiblePage = () => {
	const container = document.getElementsByClassName('pdfjs-pdf-viewer-container')[0];
	const containerRect = container.getBoundingClientRect();
	let maxVisibleHeight = 0;
	let mostVisiblePage = null;

	document.querySelectorAll('.pdf-page-container').forEach((child) => {
		const childRect = child.getBoundingClientRect();
		// Calculate how much of the height is visible inside the container
		const visibleHeight = Math.min(childRect.bottom, containerRect.bottom) - Math.max(childRect.top, containerRect.top);

		// Ensure visibility is positive
		if (visibleHeight > maxVisibleHeight) {
			maxVisibleHeight = visibleHeight;
			mostVisiblePage = child;
		}
	});

	return mostVisiblePage;
}

export {
	base64Pdf,
	getMostVisiblePage
}

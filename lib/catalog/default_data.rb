module Catalog::DefaultData
	
	def self.catalog_categories
	  [
	    { :name => "Hardware Provisioning", :description => "", :ref_id => 110},
	    { :name => "Software Installation", :description => "", :ref_id => 120},
	    { :name => "HR Management", :description => "", :ref_id => 130},
	    { :name => "Data Services", :description => "", :ref_id => 140},
	    { :name => "Application Access", :description => "", :ref_id => 150},
	    { :name => "Facilities Management", :description => "", :ref_id => 160},
	    { :name => "Marketing", :description => "", :ref_id => 170},
	    { :name => "Finance", :description => "", :ref_id => 180},
	    { :name => "Travel Desk", :description => "", :ref_id => 190},
	    { name: "Collaboration", description: "", ref_id: 200}
	  ]
	end

	def self.multi_level_catalog_items
		[
			# Hardware Provisioning > Devices
			{
				name: "Windows Laptop",
				category: "Devices",
				short_description: "Request for a new Windows laptop",
				description: "<p>Windows Laptops are the corporate standard laptop for employees. Request for a new Windows laptop.</p><p><strong>PRODUCT FEATURES</strong></p><p>2.5 GHz Intel Core i5 Processor</p><p>750 GB Hard Drive</p><p>8 GB RAM</p><p>Microsoft Windows 11</p><p>Microsoft Office</p>",
				cost: "699",
				cost_visibility: true,
				delivery_time: "48",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "windows-laptop-new"
			},
			{
				name: "Recover Company Assets",
				category: "Devices",
				short_description: "Request to recover company hardware assets",
				description: "<p>Submit a request to recover company-owned hardware assets. This service helps track and reclaim corporate devices and equipment.</p>",
				icon_name: "recover-company-assets-new"
			},

			{
				name: "Apple iMac",
				category: "Devices",
				short_description: "Request for a new Apple iMac desktop",
				description: "<p>27-inch LED-backlit display with IPS technology; 2560*1440 resolution with support for millions of colours</p><p><strong>PRODUCT FEATURES</strong></p><p>3.2GHz quad-core Intel Core i5 processor (Turbo Boost up to 3.6 GHz) with 6MB L3 cache</p><p>8GB (two 4GB) of 1600 MHz DDR3 memory</p><p>1TB (7200-rpm)</p>",
				cost: "1299",
				cost_visibility: true,
				delivery_time: "48",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "apple-imac-new"
			},
			{
				name: "Apple MacBook",
				category: "Devices",
				short_description: "Request for a new Apple MacBook",
				description: "<p>Apple Laptops are the corporate standard laptop for employees. Request for a new Apple MacBook.</p><p><strong>PRODUCT FEATURES</strong></p><p>2.3 GHz Intel Core i7 Processor</p><p>16GB 1600MHz DDR3L RAM</p><p>512GB Hard Drive</p><p>15 inch Screen</p><p>macOS Operating System</p><p>Intel Iris Pro Graphics</p>",
				cost: "1299",
				cost_visibility: true,
				delivery_time: "48",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "apple-mac-new"
			},
			{
				name: "Office Desktop",
				category: "Devices",
				short_description: "Request for a new office desktop computer",
				description: "<p>Office Desktop computers are the corporate standard for employees requiring high-performance workstations.</p><p><strong>PRODUCT FEATURES</strong></p><p>Intel Core i5 Processor</p><p>1TB Hard Drive</p><p>16GB RAM</p><p>Microsoft Windows 11</p><p>Microsoft Office Suite</p>",
				cost: "899",
				cost_visibility: true,
				delivery_time: "48",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "desktop-new"
			},
			{
				name: "Development Laptop",
				category: "Devices",
				short_description: "Request for a new development laptop",
				description: "<p>High-performance development laptop for software developers and engineers.</p><p><strong>PRODUCT FEATURES</strong></p><p>Intel Core i7 Processor</p><p>1TB SSD Storage</p><p>32GB RAM</p><p>NVIDIA Graphics Card</p><p>Multiple OS Support</p>",
				cost: "1599",
				cost_visibility: true,
				delivery_time: "48",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "dev-laptop-new"
			},
			{
				name: "Dell Monitor",
				category: "Peripherals",
				short_description: "Request for a Dell external monitor",
				description: "<p>24-inch Dell Professional Monitor for enhanced productivity.</p><p><strong>PRODUCT FEATURES</strong></p><p>24-inch Full HD display</p><p>1920x1080 resolution</p><p>IPS technology for wide viewing angles</p><p>HDMI and VGA connectivity</p><p>Adjustable stand</p>",
				cost: "199",
				cost_visibility: true,
				delivery_time: "24",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "dell-monitor-new"
			},
			{
				name: "Logitech Wireless Mouse",
				category: "Peripherals",
				short_description: "Request for a Logitech wireless mouse",
				description: "<p>Ergonomic wireless mouse for comfortable computing.</p><p><strong>PRODUCT FEATURES</strong></p><p>2.4GHz wireless connectivity</p><p>Up to 12 months battery life</p><p>Ergonomic design</p><p>Plug-and-play setup</p><p>Compatible with Windows and Mac</p>",
				cost: "29",
				cost_visibility: true,
				delivery_time: "24",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "mouse-new"
			},
			# Application Access > Collaboration Tools
			{
				name: "Slack",
				category: "Collaboration Tools",
				short_description: "Request access to Slack workspace",
				description: "<p>Slack is a cloud-based collaboration platform that allows teams to communicate and collaborate effectively.</p><p><strong>FEATURES</strong></p><p>Real-time messaging</p><p>File sharing</p><p>Voice and video calls</p><p>Third-party integrations</p><p>Channel-based organization</p>",
				icon_name: "slack"
			},
			{
				name: "Zoom",
				category: "Collaboration Tools",
				short_description: "Request access to Zoom Pro",
				description: "<p>Zoom is a video conferencing platform that can be used through a computer desktop or mobile app and allows users to connect online for video conference meetings, webinars, and live chat.</p>",
				icon_name: "zoom-pro-new"
			},
			# Application Access > Collaboration Tools
			{
				name: "Notion",
				category: "Collaboration Tools",
				short_description: "Request access to Notion workspace",
				description: "<p>Notion is an all-in-one workspace for notes, tasks, wikis, and databases.</p><p><strong>FEATURES</strong></p><p>Note-taking and documentation</p><p>Project management</p><p>Database and spreadsheet functionality</p><p>Team collaboration</p><p>Template library</p>",
				icon_name: "notion"
			},
			{
				name: "Box",
				category: "Collaboration Tools",
				short_description: "Request access to Box cloud storage",
				description: "<p>Box is a secure cloud storage platform for file sharing and collaboration.</p><p><strong>FEATURES</strong></p><p>Secure file storage</p><p>Real-time collaboration</p><p>Version control</p><p>Advanced security features</p><p>Integration with productivity apps</p>",
				icon_name: "box"
			},
			# Application Access > Business Applications
			{
				name: "New CRM Account",
				category: "Business Applications",
				short_description: "Request a new CRM account",
				description: "<p>Raise a request for a new username and password for access to the CRM account. If the request can be linked to any of the employee's other accounts, authorization needs to be provided.</p>",
				quantity_visibility: true,
				icon_name: "newcrm-new"
			},
			{
				name: "Revoke Application Access",
				category: "Business Applications",
				short_description: "Request to revoke application access",
				description: "<p>Submit a request to revoke user access to specific business applications. This service ensures proper security protocols when access is no longer required.</p>",
				icon_name: "revoke-app-access-new"
			},
			{
				name: "Password Reset",
				category: "Business Applications",
				short_description: "Request a password reset",
				description: "<p>This will alert the Admin to provide you with a new password to access the system.</p>",
				icon_name: "password-reset-new"
			},
			{
				name: "Data Backup",
				category: "Data Services",
				short_description: "Request to backup all your data",
				description: "<p>This will periodically backup all your data on our backup servers so you don't miss anything because of complications during a release or any such unforeseen scenario.</p>",
				icon_name: "data-backup-new"
			},
			{
				name: "File Restore",
				category: "Data Services",
				short_description: "Request to restore a file",
				description: "<p>This will restore the file to its original version from the copies stored on our servers.</p>",
				icon_name: "file-restore-new"
			},
			{
				name: "Legal Hold Request",
				category: "Data Services",
				short_description: "Request legal hold on data",
				description: "<p>Submit a request to place legal hold on specific data sets to preserve them for legal or compliance purposes.</p>",
				icon_name: "legal-hold-request"
			},
			{
				name: "Microsoft Office 2013",
				category: "Software Installation",
				short_description: "Request a new MS Office license",
				description: "<p>Microsoft Office 2013, a productivity suite for Microsoft Windows. It includes extended file format support, user interface updates and support for touch among its new features.</p><p><strong>PRODUCT FEATURES</strong></p><p>Flatter look of the Ribbon interface</p><p>New visualization for scheduled tasks in Microsoft Outlook</p><p>Remodeled start screen</p><p>New graphical options in Word</p><p>Online picture support with content from Office.com, Bing.com and Flickr</p>",
				cost: "499",
				cost_visibility: true,
				delivery_time: "24",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "msoffice-new"
			},
			{
				name: "Adobe Illustrator CC",
				category: "Software Installation",
				short_description: "Request Adobe Illustrator CC license",
				description: "<p>Adobe Illustrator CC is a vector graphics editor for creating logos, illustrations, and graphics.</p><p><strong>FEATURES</strong></p><p>Vector-based design tools</p><p>Professional typography</p><p>Creative Cloud integration</p><p>Advanced drawing tools</p><p>Export to multiple formats</p>",
				cost: "599",
				cost_visibility: true,
				delivery_time: "24",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "adobe-illustrator-cc-new"
			},
			{
				name: "Adobe InDesign",
				category: "Software Installation",
				short_description: "Request Adobe InDesign license",
				description: "<p>Adobe InDesign is a desktop publishing software application for creating flyers, brochures, magazines, newspapers, and books.</p><p><strong>FEATURES</strong></p><p>Page layout and design</p><p>Typography tools</p><p>Print and digital publishing</p><p>Creative Cloud integration</p><p>Professional templates</p>",
				cost: "599",
				cost_visibility: true,
				delivery_time: "24",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "adobe-indesign-new"
			},
			{
				name: "Adobe Photoshop CS6",
				category: "Software Installation",
				short_description: "Request a new Photoshop account",
				description: "<p>Adobe Photoshop CS6 is photo-editing software developed by Adobe. This program is available for both Windows PC and Mac. Although Photoshop is designed for professional work, it can also be used to fix your images even if you've never used this kind of program before.</p><p><strong>PRODUCT FEATURES</strong></p><p>Compatible with Adobe Touch Apps</p><p>Camera RAW 7</p><p>Mercury Graphics Engine</p><p>Video-editing features</p><p>Re-imagined tools</p>",
				cost: "699",
				cost_visibility: true,
				delivery_time: "24",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "photoshop-new"
			},
			{
				name: "Adobe Premiere Pro CC",
				category: "Software Installation",
				short_description: "Request Adobe Premiere Pro CC license",
				description: "<p>Adobe Premiere Pro CC is a video editing software used by professionals for film, TV, and web video production.</p><p><strong>FEATURES</strong></p><p>Professional video editing</p><p>Multi-camera editing</p><p>Advanced audio editing</p><p>Color correction and grading</p><p>Creative Cloud integration</p>",
				cost: "699",
				cost_visibility: true,
				delivery_time: "24",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "adobe-premiere-new"
			},
			{
				name: "Design Software Kit",
				category: "Software Installation",
				short_description: "Request complete Adobe Creative Suite bundle",
				description: "<p>Complete design software bundle including Adobe Creative Suite applications for comprehensive design workflows.</p><p><strong>INCLUDES</strong></p><p>Adobe Photoshop CC</p><p>Adobe Illustrator CC</p><p>Adobe InDesign CC</p><p>Adobe Premiere Pro CC</p><p>Adobe After Effects CC</p><p>1 year license</p>",
				cost: "1999",
				cost_visibility: true,
				delivery_time: "48",
				delivery_time_visibility: true,
				quantity_visibility: true,
				icon_name: "software-design-kit-new",
				package: true
			}
		]
	end

	def self.catalog_items
		if seed_multi_level_category_and_item?
			multi_level_catalog_items
		else
			[
				{name: "Office Desktop", category: "Hardware Provisioning",
				description: "<p class='fixture-sitem'>Request for a new desktop computer. <p><p>PRODUCT FEATURES</p>
							<p>Dell Inspiron i3646-1000BLK Desktop</p>
							<p>Intel Celeron J1800 Processor</p>
							<p>4GB DDR3</p>
							<p>500 GB 5400 rpm Hard Drive</p>
							<p>Windows 8.1</p></p></p>",
				short_description: "Request to be assigned a new desktop computer", cost: "299", cost_visibility: true, delivery_time: "48",
				delivery_time_visibility: true, quantity_visibility: true, icon_name: "desktop-new", ci_type: "Desktop", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },
				{name: "Windows Laptop", category: "Hardware Provisioning",
				description: "<p class='fixture-sitem'>Windows Laptops are the corporate standard laptop for employees. Request for a
							new Windows laptop. <p>
							<p>PRODUCT FEATURES</p>
							<p>2.5 GHz Intel Core i5 Processor</p>
							<p>750 GB Hard Drive</p>
							<p>8 GB RAM</p>
							<p>Microsoft Windows 8</p>
							<p>Microsoft Office</p> </p></p>",
				short_description: "Request for a new Laptop", cost: "699", cost_visibility: true, delivery_time: "48",
				delivery_time_visibility: true, quantity_visibility: true, icon_name: "windows-laptop-new", ci_type: "Laptop", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },
				{name: "Microsoft Office 2013", category: "Software Installation",
				description: "<p class='fixture-sitem'>Microsoft Office 2013, a productivity suite for Microsoft Windows.
						It includes extended file format support, user interface updates and support for touch among its new features.
						Office 2013 is suitable for IA-32 and x64 systems and requires Windows 7.<p><p>PRODUCT FEATURES</p><p>Flatter
						look of the Ribbon interface and subtle animations when typing or selecting (Word and Excel)</p><p>A new visualization
						for scheduled tasks in Microsoft Outlook</p><p>Remodeled start screen</p><p>New graphical options in Word</p><p>Objects
						such as images can be freely moved</p><p>Online picture support with content from Office.com, Bing.com and Flickr</p>
						<p>Ability to return to the last viewed or edited location in Word and PowerPoint</p><p>New slide designs, animations
						and transitions in PowerPoint 2013</p><p>Support for Outlook.com and Hotmail.com in Outlook</p><p>Support for
						integration with Skype, Yammer and SkyDrive</p><p>IMAP special folders support</p></p></p>",
				short_description: "Request a new MS Office license", cost_visibility: true, cost: "499", delivery_time: "24",
				delivery_time_visibility: true, quantity_visibility: true, icon_name:  "msoffice-new"},
				{name: "Adobe Photoshop CS6", category: "Software Installation",
				description: "<p class='fixture-sitem'>Adobe Photoshop CS6 is photo-editing software developed by Adobe. This program is
				available for both Windows PC and Mac. Although Photoshop is designed for professional work, it can also be used to fix
				your images even if you're never used this kind of program before. New users can perform simple adjustments to their photos,
				while other more complex tasks may require some tutorials first. <p><p> PRODUCT FEATURES </p><p>Compatible with
				Adobe Touch Apps</p><p>Camera RAW 7</p><p>Mercury Graphics Engine</p><p>Video-editing features</p><p>Re-imagined tools
				</p></p><p><p>SYSTEM REQUIREMENTS</p><p>Operating system: Windows XP or higher</p><p>Processor: Intel Pentium 4
				or AMD equivalent</p><p>RAM: 1 GB or higher</p><p>Hard disk: 1 GB free space available</p></p></p>",
				short_description: "Request a new Photoshop account", cost: 699, cost_visibility: true, delivery_time: "24",
				delivery_time_visibility: true, quantity_visibility: true, icon_name:  "photoshop-new"},
				{name: "Employee On-boarding", category: "HR Management",
				description: "Raise a request for the New Employee kit which will include the ID card,
							tee shirt, stickers, a bag and a laptop (for certain grades)",
				short_description: "Request a New Employee kit", icon_name:  "newhire-new", package: true, create_child: true},
				{name: "Data Backup", category: "Data Services",
				description: "This will periodically backup all your data on our backup servers so you don't miss anything
							because of complications during a release or any such unforeseen scenario.",
				short_description: "Request to backup all your data", icon_name:  "data-backup-new"},
				{name: "File restore", category: "Data Services",
				description: "This will restore the file to its original version from the copies stored on our servers.",
				short_description: "Request to restore the file", icon_name:  "file-restore-new"},
				{name: "New CRM Account", category: "Application Access",
				description: "Raise a request for a new username and password for access to the CRM account.
						If the request can be linked to any of the employee's other accounts, authorization needs to be provided. ",
				short_description: "Request a new CRM account", quantity_visibility: true, icon_name:  "newcrm-new"},
				{name: "Password Reset", category: "Application Access",
				description: "This will alert the Admin to give you a new password with which to access the system.",
				short_description: "Request a new password ", icon_name:  "password-reset-new"},
				{name: 'Zoom', category: 'Collaboration',
				description: 'Zoom is a video conferencing platform that can be used through a computer desktop or mobile app and allows users to connect online for video conference meetings, webinars, and live chat. It facilitates intelligent, modern collaboration through team chat, phone, meetings, omnichannel cloud contact center, smart recordings, and whiteboarding.',
				short_description: 'Request Access for Zoom', icon_name: 'zoom-pro-new'},
				{name: "Apple MacBook", category: "Hardware Provisioning",
				description: "<p class='fixture-sitem'>Apple Laptops are the corporate standard laptop for employees. Request for a new
						Apple MacBook. <p><p> PRODUCT FEATURES </p><p>2.3 GHz Intel Core i7 Processor</p>
						<p>16GB 1600MHz DDR3L RAM</p><p>512GB Hard Drive</p><p>15 inch Screen</p><p>Mac OS X Mavericks Operating System
						</p><p>Intel Iris Pro Graphics, NVIDIA GeForce GT 750M with 2GB of GDDR5</p></p></p> ",
				short_description: "Request for a new Apple MacBook.", cost: "1299", cost_visibility: true, delivery_time: "48",
				delivery_time_visibility: true, quantity_visibility: true, icon_name:  "apple-mac-new", ci_type: "Laptop", product: "Apple Macbook Air 13", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },
				{name: "Development Laptop", category: "Hardware Provisioning",
				description: "<p class='fixture-sitem'>Dell XPS 13. The corporate standard laptop for developers. High performance
						processing and storage. Request for a new development laptop. <p><p>PRODUCT FEATURES</p>
						<p>3.1 GHz Intel Core i7 processor</p><p>250 GB or 500 GB Solid State Drive</p><p>8 GB RAM</p>
						<p>Microsoft Windows 8 or Ubuntu</p><p>Tomcat, Eclipse, Firefox, Chrome</p></p></p>",
				short_description: "Request for a new development laptop.", cost: "879", cost_visibility: true, delivery_time: "48",
				delivery_time_visibility: true, quantity_visibility: true, icon_name:  "dev-laptop-new", ci_type: "laptop", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },
				{name: "Apple iMac", category: "Hardware Provisioning",
				description: "<p class='fixture-sitem'>27-inch (diagonal) LED-backlit display with IPS technology; 2560*1440 resolution with
						support for millions of colours<p><p>PRODUCT FEATURES</p><p>3.2GHz quad-core Intel Core i5 processor
						(Turbo Boost upto 3.6 GHz) with 6MB L3 cache</p><p>8GB (two 4GB) of 1600 MHz DDR3 memory</p><p>1TB (7200-rpm)
						hard drive</p><p>NVIDIA GeForce GT 755M graphics processor with 1GB of GDDR5 memory</p><p>FaceTime HD camera</p>
						</p></p>",
				short_description: "Request for a new Apple iMac.", cost: "1099", cost_visibility: true, delivery_time: "48",
				delivery_time_visibility: true, quantity_visibility: true, icon_name:  "apple-imac-new", ci_type: "Computer", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },

				{name: "Dell Monitor", category: "Hardware Provisioning",
				description: "Dell 22 inch Monitor",
				short_description: "Request for a new Monitor", cost: "87.50", cost_visibility: true, delivery_time: "24",
				delivery_time_visibility: true, quantity_visibility: true, icon_name: "dell-monitor-new", ci_type: "Monitor", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },

				{name: "Logitech Wireless Mouse", category: "Hardware Provisioning",
				description: "Request for a Logitech Wireless Mouse",
				short_description: "Logitech Wireless Mouse is available on request for anyone who has been issued a laptop.", cost: "19.99", cost_visibility: true,
				quantity_visibility: true, icon_name: "mouse-new", ci_type: "Consumable", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },

				{name: "Employee Off-boarding", category: "HR Management",
				description: "Request to off-board an employee",
				short_description: "Request to off-board an employee", icon_name:  "employee-offboarding-new", package: true, create_child: true },

				{name: "Exit Interview", category: "HR Management",
				description: "Request for exit interview",
				short_description: "Request for exit interview", icon_name:  "exit-interview-new"},

				{name: "ID Card", category: "HR Management",
				description: "Request an ID card",
				short_description: "Request an ID card", icon_name:  "id-card-new"},

				{name: "Employment Verification Letter", category: "HR Management",
				description: "Request for employee verification",
				short_description: "Request for employee verification", icon_name:  "employment-verification-letter-new"},

				{name: "Maintenance Request", category: "Facilities Management",
				description: "Request for Maintenance Services",
				short_description: "Request for Maintenance Services", icon_name:  "maintenance-request-new"},

				{name: "Parking Permit", category: "Facilities Management",
				description: "Request a Parking Permit", short_description: "Request a Parking Permit", icon_name:  "parking-permit-new"},

				{name: "Workstation Setup", category: "Facilities Management", description: "Request to setup a workstation",
				short_description: "Request to setup a workstation", icon_name:  "workstation-setup-new"},

				{name: "Meeting Room", category: "Facilities Management", description: "Request a Meeting Room",
				short_description: "Request a Meeting Room", icon_name:  "meeting-room-new"},

				{name: "Guest Access", category: "Facilities Management", description: "Request for Guest Access",
				short_description: "Request for Guest Access", icon_name:  "guest-access-new"},

				{name: "Office Supplies", category: "Facilities Management", description: "Request for Office Supplies",
				short_description: "Request for Office Supplies", icon_name:  "office-supplies-new", quantity_visibility: true, ci_type: "Consumable", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },

				{name: "Event Registration", category: "Marketing", description: "Request to process event registration",
				short_description: "Request to process event registration", icon_name:  "event-registration-new"},

				{name: "Web Page Content", category: "Marketing", description: "Request for Web Page Content",
				short_description: "Request for Web Page Content", icon_name:  "web-page-content-new"},

				{name: "Email Marketing", category: "Marketing", description: "Request for Email Marketing",
				short_description: "Request for Email Marketing", icon_name:  "email-marketing-new"},

				{name: "Revoke Application Access", category: "Application Access", description: "Request to revoke application access",
				short_description: "Request to revoke application access", icon_name:  "revoke-app-access-new"},

				{name: "Recover Company Assets", category: "Hardware Provisioning", description: "Request to recover company assets",
				short_description: "Request to recover company assets", icon_name:  "recover-company-assets-new"},

				{name: "Email Access", category: "HR Management", description: "Request to create an email ID",
				short_description: "Request to create an email ID", icon_name:  "email-access-new"},

				{name: "Design Software Kit", category: "Software Installation", description: "Request for design software",
				short_description: "Request for design software", icon_name:  "software-design-kit-new", package: true},

				{name: "Adobe Illustrator CC", category: "Software Installation", description: "The industry-standard vector graphics software
				used worldwide by designers to create digital graphics, illustrations, and typography for all kinds of media: print, web, interactive,
				video, and mobile. 20GB of cloud storage to keep your files organized across multiple computers and share your work with colleagues
				and clients. <br><br><b>Features</b> : <br>Touch Type Tool<br>Images in brushes<br>Font search <br>Multiple-file place<br>CSS
				extraction<br>Sync Colors<br>File Packaging <br>Platform : <br>Windows 8, Windows 7, Mac OS X 10.7 Lion, Mac OS X 10.6 Snow Leopard<br>
				<br><b>System Requirements <br><br></b>Windows : <br><ul><li>Intel Pentium 4 or AMD Athlon 64 processor (2GHz or faster)</li><li>
				Microsoft Windows 7 with Service Pack 1 or Windows 8</li><li>1GB of RAM (3GB recommended) for 32 bit; 2GB of RAM (8GB recommended)
				for 64 bit</li><li>2GB of available hard-disk space for installation;</li></ul>Mac OS : <br><ul><li>Multicore Intel processor with
				64-bit support</li><li>Mac OS X v10.6.8, v10.7, or v10.8</li><li>2GB of RAM (8GB recommended)</li><li>2GB of available hard-disk space
				for installation </li></ul>",
				short_description: "Request for Adobe Illustrator CC", icon_name:  "adobe-illustrator-cc-new"},

				{name: "Adobe indesign", category: "Software Installation", description: "With InDesign CC, you can design, preflight, and
				publish a broad range of content in print, online, and for tablet apps. Create page layouts quickly and efficiently with precise
				control over typography, using built-in creative tools and an intuitive design environment. Under-the-hood improvements and native
				64-bit support let you work fast, even on the most complex documents.<br><br><b>Product Features</b><br><br>Professional page layout
				software for print and digital publishing, built for designers, prepress and production professionals, and print service providers
				<br>The full version of InDesign CC to download, install, and run on your computer<br>Immediate access to all the latest updates and
				new features as soon as they're released<br>20 GB of cloud storage to keep your files organized across multiple computers and share
				your work with colleagues and clients<br>Easy syncing of your InDesign settings across multiple computers with Adobe Creative Cloud
				<br>Growing library of expert video tutorials to help you learn and master new skills<br>Professional online portfolio with Behance
				ProSite<br>Installation on up to two computers - Mac or PC<br><br>Platform : Windows 8, Windows 7, Mac OS X 10.7 Lion, Mac OS X 10.6
				Snow Leopard<br><br><b>System Requirements </b><br>Windows <br><ul><li>Intel Pentium 4 or AMD Athlon 64 processor</li><li>Microsoft
				Windows 7 with Service Pack or Windows 8</li><li>2 GB RAM (8 GB recommended)</li><li>2.6 GB of available hard-disk space for
				installation</li></ul>Mac OS <br><ul><li>Multicore Intel processor</li><li>Mac OS X v10.6.8, v10.7, or v10.8</li><li>2 GB RAM
				(8 GB recommended)</li><li>2.6 GB of available hard-disk space for installation</li></ul>",
				short_description: "Raise a request to install Adobe Indesign", icon_name:  "adobe-indesign-new"},

				{name: "Adobe Premiere Pro CC", category: "Software Installation", description: "Edit video faster and more fluidly than ever
				before with the powerful, more connected Adobe Premiere Pro CC. Dozens of brand-new features, including a redesigned timeline,
				improved media management, and streamlined color grading, allow you keep the focus on your creative work.<br><br><b>Product Features
				</b><br> The powerful, customizable, and high-performance nonlinear editing software for video professionals <br> The full version of
				Adobe Premiere Pro CC to download, install, and run on your computer<br> Immediate access to all the latest updates and new features
				as soon as they're released<br> Easy syncing of your Adobe Premiere Pro settings to any computer in any edit bay in the world<br>
				A growing library of expert video tutorials to help you get up to speed quickly and master new skills<br> A professional online
				portfolio with Behance ProSite, where you can showcase posters, artboards, photos, and other collateral from your video projects
				<br> Installation on up two computers - Mac or PC<br><br>Platform : Windows 8, Windows 7, Mac OS X 10.7 Lion, Mac OS X 10.8 Mountain
				Lion<br><br><b>System Requirements </b><br><br>Windows <br><ul><li> Intel Core 2 Duo or AMD Phenom II processor; 64-bit support
				required</li><li> Microsoft Windows 7 with Service Pack 1 (64 bit) or Windows 8 (64 bit)</li><li> 4GB of RAM (8GB recommended)</li>
				<li> 4GB of available hard-disk space for installation</li></ul><br>Mac OS<br><ul><li> Multicore Intel processor with 64-bit
				support</li><li> Mac OS X v10.7 or v10.8</li><li> 4GB of RAM (8GB recommended)</li><li> 4GB of available hard-disk space for
				installation</li></ul>",
				short_description: "Raise a request to install Adobe Premiere Pro CC", icon_name:  "adobe-premiere-new"},

				{name: "Remove From Payroll", category: "Finance", description: "Request to remove from Payroll",
				short_description: "Request to remove from Payroll", icon_name:  "remove-from-payroll-new"},

				{name: "Payroll Setup", category: "Finance", description: "Request to setup Payroll",
				short_description: "Request to setup Payroll", icon_name:  "payroll-setup-new"},

				{name: "Travel Reimbursement", category: "Finance", description: "Request for Travel Reimbursement",
				short_description: "Request for Travel Reimbursement", icon_name:  "travel-reimbursement-new"},

				{name: "Book Flight Tickets", category: "Travel Desk", description: "Request to book flight tickets",
				short_description: "Request to book flight tickets", icon_name:  "book-flight-tickets-new"},

				{name: "Book Accommodation", category: "Travel Desk", description: "Request to book accommodation",
				short_description: "Request to book accommodation", icon_name:  "book-accommodation-new"},

				{name: "Car Rental", category: "Travel Desk", description: "Request for car rental service",
				short_description: "Request for car rental service", icon_name:  "car-rental-new"},

				{name: "Slack", category: "Collaboration", description: "Slack is a cloud-based collaboration tool that allows teams to communicate in real-time via chat in public or private channels. Easily chat and share images, text snippets, and files with groups or individuals, public or private.",
				short_description: "Request access to Slack", icon_name: "slack"},

				{name: "Notion", category: "Collaboration", description: "Notion is a collaboration platform that includes kanban boards, tasks, wikis and databases. It is a workspace for note-taking, knowledge and data management, and project and task management. It has file management in a single workspace, allowing users to comment on ongoing projects, participate in discussions, and receive feedback.",
				short_description: "Request access to Notion", icon_name: "notion"},

				{name: "Box", category: "Collaboration", description: "Box is a secure, easy-to-use platform built for the entire content lifecycle, from file creation and sharing, to co-editing, e-signature, classification, and retention. Keep your files safe with cloud-native security and compliance capabilities like granular access controls, watermarking, and classification.",
				short_description: "Request access to Box", icon_name: "box"},

				{name: "Employee Travel", category: "Travel Desk", description: "Request to process Employee Travel",
				short_description: "Request to process Employee Travel", icon_name:  "employee-travel-new", package: true, create_child: true},

				{name: "Legal Hold Request", category: "Data Services", description: "Submit a request for placing a legal hold on employee data",
        		short_description: "Submit a request for placing a legal hold on employee data", icon_name: "legal-hold-request"},
			]
		end
    end

	def self.catalog_item_fields
		[
			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Password Reset", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1},
			{:name => "To Which Application Service?", :label => "Application", :description => "", :item => "Password Reset", :column_name => "string_ri_02", :field_type => "custom_dropdown", :col_type => "dropdown", :choices => [["CRM"],["Email"], ["Active Directory Login"]], :position => 2, :visible_in_portal => 1},

			{:name => "When do you need this service?", :label => "When do you need this service?", :description => "", :item => "New CRM Account", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 1, :visible_in_portal => 1},

			{name: "Source Location", label: "Source Location", description: "", item: "File restore", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1},
			{name: "Target Location", label: "Target Location", description: "", item: "File restore", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1},
			{name: "When do you want to Restore?", label: "When do you want to Restore?", description: "", item: "File restore", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1},

			{:name => "Database Name", :label => "Database Name", :description => "", :item => "Data Backup", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1},
			{:name => "Backup time", :label => "Backup time", :description => "", :item => "Data Backup", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 2, :visible_in_portal => 1},

			{:name => "Employee First Name", :label => "Employee First Name", :description => "", :item => "Employee On-boarding", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee Last Name", :label => "Employee Last Name", :description => "", :item => "Employee On-boarding", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Job Title", :label => "Job Title", :description => "", :item => "Employee On-boarding", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Employee Type", :label => "Employee Type", :description => "", :item => "Employee On-boarding", :column_name => "string_ri_04", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 4, :choices => [["Full Time"], ["Part Time"]], :visible_in_portal => 1},
			{:name => "Start Date", :label => "Start Date", :description => "", :item => "Employee On-boarding", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 5, :visible_in_portal => 1},
			{:name => "Location", :label => "Location", :description => "", :item => "Employee On-boarding", :column_name => "string_ri_05", :field_type => "custom_text", :col_type => "text", :position => 6, :visible_in_portal => 1},

			{:name => "Memory", :label => "Memory", :description => "", :item => "Office Desktop", :column_name => "string_ri_02", :field_type => "custom_dropdown", :col_type => "dropdown", :choices => [["4 GB"], ["8 GB"]], :position => 2, :visible_in_portal => 1},
			{:name => "Disk Space", :label => "Disk Space", :description => "", :item => "Office Desktop", :column_name => "string_ri_03", :field_type => "custom_dropdown", :col_type => "dropdown", :choices => [["250 GB"], ["500 GB"]], :position => 3, :visible_in_portal => 1},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Employee Off-boarding", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Employee Off-boarding", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Department", :label => "Department", :description => "", :item => "Employee Off-boarding", :column_name => "string_ri_03", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 3, :choices => [["HR"], ["Marketing"], ["Legal"], ["Finance"], ["IT"], ["Development"], ["Sales"]], :visible_in_portal => 1, :required => true},
			{:name => "Job Title", :label => "Job Title", :description => "", :item => "Employee Off-boarding", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "End Date", :label => "End Date", :description => "", :item => "Employee Off-boarding", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 5, :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Exit Interview", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Exit Interview", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Department", :label => "Department", :description => "", :item => "Exit Interview", :column_name => "string_ri_03", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 3, :choices => [["HR"], ["Marketing"], ["Legal"], ["Finance"], ["IT"], ["Development"], ["Sales"]], :visible_in_portal => 1, :required => true},
			{:name => "Job Title", :label => "Job Title", :description => "", :item => "Exit Interview", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "End Date", :label => "End Date", :description => "", :item => "Exit Interview", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 5, :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "ID Card", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "ID Card", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Department", :label => "Department", :description => "", :item => "ID Card", :column_name => "string_ri_03", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 3, :choices => [["HR"], ["Marketing"], ["Legal"], ["Finance"], ["IT"], ["Development"], ["Sales"]], :visible_in_portal => 1, :required => true},
			{:name => "Job Title", :label => "Job Title", :description => "", :item => "ID Card", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "Blood Group", :label => "Blood Group", :description => "", :item => "ID Card", :column_name => "string_ri_05", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 5, :choices => [["O+"], ["O-"], ["A+"], ["A-"], ["B+"], ["B-"], ["AB+"], ["AB-"]], :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Employment Verification Letter", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Employment Verification Letter", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Reason For Verification", :label => "Reason For Verification", :item => "Employment Verification Letter", :column_name => "text_ri_01", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Organization Name", :label => "Organization Name", :description => "", :item => "Employment Verification Letter", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "Contact Person", :label => "Contact Person", :description => "", :item => "Employment Verification Letter", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 5, :visible_in_portal => 1, :required => true},
			{:name => "Address", :label => "Address", :item => "Employment Verification Letter", :column_name => "text_ri_02", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 6, :visible_in_portal => 1},
			{:name => "Contact Email", :label => "Contact Email", :description => "", :item => "Employment Verification Letter", :column_name => "string_ri_05", :field_type => "custom_text", :col_type => "text", :position => 7, :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Maintenance Request", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Department", :label => "Department", :description => "", :item => "Maintenance Request", :column_name => "string_ri_02", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 2, :choices => [["HR"], ["Marketing"], ["Legal"], ["Finance"], ["IT"], ["Development"], ["Sales"]], :visible_in_portal => 1},
			{:name => "Workstation", :label => "Workstation", :description => "", :item => "Maintenance Request", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Type of Service", :label => "Type of Service", :description => "", :item => "Maintenance Request", :column_name => "string_ri_04", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 4, :choices => [["Minor Manitenance"], ["Replace Light Bulbs"], ["Change Lock/ Key"], ["Troubleshoot electrical/mechanical equipment"]], :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Parking Permit", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Parking Permit", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Vehicle Type", :label => "Vehicle Type", :description => "", :item => "Parking Permit", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 3, :visible_in_portal => 1},
			{:name => "Licence Plate", :label => "Licence Plate", :description => "", :item => "Parking Permit", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},

			{:name => "Department", :label => "Department", :description => "", :item => "Workstation Setup", :column_name => "string_ri_01", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 1, :choices => [["HR"], ["Marketing"], ["Legal"], ["Finance"], ["IT"], ["Development"], ["Sales"]], :visible_in_portal => 1},
			{:name => "Location", :label => "Location", :description => "", :item => "Workstation Setup", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Phone", :label => "Phone", :description => "", :item => "Workstation Setup", :column_name => "boolean_ri_01", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 3, :visible_in_portal => 1},
			{:name => "Monitor", :label => "Monitor", :description => "", :item => "Workstation Setup", :column_name => "boolean_ri_02", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 4, :visible_in_portal => 1},
			{:name => "Keyboard ", :label => "Keyboard ", :description => "", :item => "Workstation Setup", :column_name => "boolean_ri_03", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 5, :visible_in_portal => 1},

			{:name => "Room Name", :label => "Room Number/Name", :description => "", :item => "Meeting Room", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "From", :label => "From", :description => "", :item => "Meeting Room", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "To", :label => "To", :description => "", :item => "Meeting Room", :column_name => "datetime_ri_02", :field_type => "custom_date", :col_type => "date", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Name", :label => "Name", :description => "", :item => "Meeting Room", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "Reason", :label => "Reason", :item => "Meeting Room", :column_name => "text_ri_01", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 5, :visible_in_portal => 1},

			{:name => "Name", :label => "Name", :description => "", :item => "Guest Access", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Address", :label => "Address", :item => "Guest Access", :column_name => "text_ri_01", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 2, :visible_in_portal => 1},
			{:name => "Phone", :label => "Phone", :description => "", :item => "Guest Access", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Reason for Visit", :label => "Reason for Visit", :description => "", :item => "Guest Access", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "Contact Person", :label => "Contact Person", :description => "", :item => "Guest Access", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 5, :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Office Supplies", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Office Supplies", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Supplies Required", :label => "Supplies Required", :item => "Office Supplies", :column_name => "text_ri_01", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 3, :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Event Registration", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Event Registration", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Email", :label => "Email", :description => "", :item => "Event Registration", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Job Title", :label => "Job Title", :description => "", :item => "Event Registration", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "Event Name", :label => "Event Name", :description => "", :item => "Event Registration", :column_name => "string_ri_05", :field_type => "custom_text", :col_type => "text", :position => 5, :visible_in_portal => 1, :required => true},
			{:name => "Location", :label => "Location", :description => "", :item => "Event Registration", :column_name => "string_ri_06", :field_type => "custom_text", :col_type => "text", :position => 6, :visible_in_portal => 1, :required => true},
			{:name => "Date", :label => "Date", :description => "", :item => "Event Registration", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 7, :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Revoke Application Access", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Revoke Application Access", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Applications ", :label => "Applications ", :description => "", :item => "Revoke Application Access", :column_name => "string_ri_03", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 3, :choices => [["GitHub"], ["Google Analytics"]], :visible_in_portal => 1, :required => true},
			{:name => "Email", :label => "Email", :description => "", :item => "Revoke Application Access", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			
			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Recover Company Assets", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Recover Company Assets", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Laptop", :label => "Laptop", :description => "", :item => "Recover Company Assets", :column_name => "boolean_ri_01", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 3, :visible_in_portal => 1},
			{:name => "Keyboard", :label => "Keyboard", :description => "", :item => "Recover Company Assets", :column_name => "boolean_ri_02", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 4, :visible_in_portal => 1},
			{:name => "ID Card", :label => "ID Card", :description => "", :item => "Recover Company Assets", :column_name => "boolean_ri_03", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 5, :visible_in_portal => 1},
			{:name => "Phone", :label => "Phone", :description => "", :item => "Recover Company Assets", :column_name => "boolean_ri_04", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 6, :visible_in_portal => 1},
			{:name => "Mobile ", :label => "Mobile ", :description => "", :item => "Recover Company Assets", :column_name => "boolean_ri_05", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 7, :visible_in_portal => 1},
			{:name => "Other", :label => "Other", :item => "Recover Company Assets", :column_name => "text_ri_01", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 8, :visible_in_portal => 1},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Email Access", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Email Access", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Job Title", :label => "Job Title", :description => "", :item => "Email Access", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 3, :visible_in_portal => 1},
			{:name => "Department", :label => "Department", :description => "", :item => "Email Access", :column_name => "string_ri_04", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 4, :choices => [["HR"], ["Marketing"], ["Legal"], ["Finance"], ["IT"], ["Development"], ["Sales"]], :visible_in_portal => 1},
		
			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Remove From Payroll", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Remove From Payroll", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Department", :label => "Department", :description => "", :item => "Remove From Payroll", :column_name => "string_ri_03", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 3, :choices => [["HR"], ["Marketing"], ["Legal"], ["Finance"], ["IT"], ["Development"], ["Sales"]], :visible_in_portal => 1, :required => true},
			
			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Payroll Setup", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Bank Name", :label => "Bank Name", :description => "", :item => "Payroll Setup", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Direct Deposit", :label => "Direct Deposit", :description => "", :item => "Payroll Setup", :column_name => "boolean_ri_01", :field_type => "custom_checkbox", :col_type => "checkbox", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Account Number", :label => "Account Number", :description => "", :item => "Payroll Setup", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "Account Type", :label => "Account Type", :description => "", :item => "Payroll Setup", :column_name => "string_ri_04", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 5, :choices => [["Savings"], ["Current"]], :visible_in_portal => 1, :required => true},
			{:name => "Routing Number", :label => "Routing Number", :description => "", :item => "Payroll Setup", :column_name => "string_ri_05", :field_type => "custom_text", :col_type => "text", :position => 6, :visible_in_portal => 1, :required => true},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Travel Reimbursement", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Travel Reimbursement", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Bank Account", :label => "Bank Account", :description => "", :item => "Travel Reimbursement", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Food Expense", :label => "Food Expense", :description => "", :item => "Travel Reimbursement", :column_name => "decimal_ri_01", :field_type => "custom_decimal", :col_type => "decimal", :position => 4, :visible_in_portal => 1},
			{:name => "Lodging Expense", :label => "Lodging Expense", :description => "", :item => "Travel Reimbursement", :column_name => "decimal_ri_02", :field_type => "custom_decimal", :col_type => "decimal", :position => 5, :visible_in_portal => 1},
			{:name => "Transportation Expense", :label => "Transportation Expense", :description => "", :item => "Travel Reimbursement", :column_name => "decimal_ri_03", :field_type => "custom_decimal", :col_type => "decimal", :position => 6, :visible_in_portal => 1},
			{:name => "Other ", :label => "Other", :description => "", :item => "Travel Reimbursement", :column_name => "decimal_ri_04", :field_type => "custom_decimal", :col_type => "decimal", :position => 7, :visible_in_portal => 1},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Book Flight Tickets", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Start Date", :label => "Start Date", :description => "", :item => "Book Flight Tickets", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "End Date", :label => "End Date", :description => "", :item => "Book Flight Tickets", :column_name => "datetime_ri_02", :field_type => "custom_date", :col_type => "date", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "From Location", :label => "From (Location)", :description => "", :item => "Book Flight Tickets", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "To Location", :label => "To (Location)", :description => "", :item => "Book Flight Tickets", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 5, :visible_in_portal => 1, :required => true},
			{:name => "Email", :label => "Email", :description => "", :item => "Book Flight Tickets", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 6, :visible_in_portal => 1},

			{:name => "Name", :label => "Name", :description => "", :item => "Book Accommodation", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Email", :label => "Email", :description => "", :item => "Book Accommodation", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Phone", :label => "Phone", :description => "", :item => "Book Accommodation", :column_name => "integer_ri_01", :field_type => "custom_number", :col_type => "number", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "Location", :label => "Location", :description => "", :item => "Book Accommodation", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "From", :label => "From", :description => "", :item => "Book Accommodation", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 5, :visible_in_portal => 1, :required => true},
			{:name => "To", :label => "To", :description => "", :item => "Book Accommodation", :column_name => "datetime_ri_02", :field_type => "custom_date", :col_type => "date", :position => 6, :visible_in_portal => 1, :required => true},
			{:name => "Additional Details", :label => "Additional Details", :item => "Book Accommodation", :column_name => "text_ri_01", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 7, :visible_in_portal => 1},
			{:name => "Preferences", :label => "Preferences", :item => "Book Accommodation", :column_name => "text_ri_02", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 8, :visible_in_portal => 1},

			{:name => "Name", :label => "Name", :description => "", :item => "Car Rental", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Location", :label => "Location", :description => "", :item => "Car Rental", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "From", :label => "From", :description => "", :item => "Car Rental", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 3, :visible_in_portal => 1, :required => true},
			{:name => "To", :label => "To", :description => "", :item => "Car Rental", :column_name => "datetime_ri_02", :field_type => "custom_date", :col_type => "date", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "Phone", :label => "Phone", :description => "", :item => "Car Rental", :column_name => "integer_ri_01", :field_type => "custom_number", :col_type => "number", :position => 5, :visible_in_portal => 1, :required => true},
			{:name => "Email", :label => "Email", :description => "", :item => "Car Rental", :column_name => "string_ri_03", :field_type => "custom_text", :col_type => "text", :position => 6, :visible_in_portal => 1, :required => true},
			{:name => "Additional Details", :label => "Additional Details", :item => "Car Rental", :column_name => "text_ri_01", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 7, :visible_in_portal => 1},
			{:name => "Preferences", :label => "Preferences", :item => "Car Rental", :column_name => "text_ri_02", :field_type => "custom_paragraph", :col_type => "paragraph", :position => 8, :visible_in_portal => 1},

			{:name => "Employee Name", :label => "Employee Name", :description => "", :item => "Employee Travel", :column_name => "string_ri_01", :field_type => "custom_text", :col_type => "text", :position => 1, :visible_in_portal => 1, :required => true},
			{:name => "Employee ID", :label => "Employee ID", :description => "", :item => "Employee Travel", :column_name => "string_ri_02", :field_type => "custom_text", :col_type => "text", :position => 2, :visible_in_portal => 1, :required => true},
			{:name => "Reason For Travel", :label => "Reason For Travel", :description => "", :item => "Employee Travel", :column_name => "string_ri_03", :field_type => "custom_dropdown", :col_type => "dropdown", :position => 3, :choices => [["Event"], ["Business Meeting"]], :visible_in_portal => 1, :required => true},
			{:name => "Place", :label => "Place", :description => "", :item => "Employee Travel", :column_name => "string_ri_04", :field_type => "custom_text", :col_type => "text", :position => 4, :visible_in_portal => 1, :required => true},
			{:name => "From", :label => "From", :description => "", :item => "Employee Travel", :column_name => "datetime_ri_01", :field_type => "custom_date", :col_type => "date", :position => 5, :visible_in_portal => 1, :required => true},
			{:name => "To", :label => "To", :description => "", :item => "Employee Travel", :column_name => "datetime_ri_02", :field_type => "custom_date", :col_type => "date", :position => 6, :visible_in_portal => 1, :required => true},

		]

	end

	def self.multi_level_additional_items_list
		{
			'Design Software Kit': { 'Adobe Photoshop CS6': false, 'Adobe Illustrator CC': false, 'Adobe indesign': false, 'Adobe Premiere Pro CC': false }
		}
	end

	def self.additional_items_list
		if seed_multi_level_category_and_item?
			multi_level_additional_items_list
		else
			{
				'Employee On-boarding': {'Apple MacBook': false, 'Microsoft Office 2013': false, 'ID Card': true, 'Email Access': false, 'Workstation Setup': false, 'Payroll Setup': false},
				'Employee Travel': {'Book Flight Tickets': true, 'Event Registration': false, 'Book Accommodation': false, 'Car Rental': false},
				'Design Software Kit': {'Adobe Photoshop CS6': false, 'Adobe Illustrator CC': false, 'Adobe indesign': false, 'Adobe Premiere Pro CC': false},
				'Employee Off-boarding': {'Remove From Payroll': true, 'Revoke Application Access': false, 'Recover Company Assets': false, 'Exit Interview': true}
			}
		end
	end
	def self.multi_level_catalog_categories
		[
			# Level 1: Top-level categories (IT-focused subset)
			{ name: "Application Access", description: "Application access and user management", ref_id: 110, ancestry_depth: 0},
			{ name: "Software Installation", description: "Software installation and licensing", ref_id: 120, ancestry_depth: 0},
			{ name: "Hardware Provisioning", description: "Hardware equipment and devices", ref_id: 130, ancestry_depth: 0},
			{ name: "Data Services", description: "Data management and storage services", ref_id: 140, ancestry_depth: 0},

			# Level 2: Sub-categories under Application Access
			{ name: "Collaboration Tools", description: "Team collaboration applications", ref_id: 111, parent_name: "Application Access", ancestry_depth: 1},
			{ name: "Business Applications", description: "Business process applications", ref_id: 112, parent_name: "Application Access", ancestry_depth: 1},

			# Level 2: Sub-categories under Hardware Provisioning
			{ name: "Devices", description: "Computer and mobile devices", ref_id: 131, parent_name: "Hardware Provisioning", ancestry_depth: 1},
			{ name: "Peripherals", description: "Computer peripherals and accessories", ref_id: 132, parent_name: "Hardware Provisioning", ancestry_depth: 1}
		]
	end

  def self.it_catalog_categories
	if seed_multi_level_category_and_item?
		multi_level_catalog_categories
	else
		[
			{ name: "Hardware Provisioning", description: "", ref_id: 110},
			{ name: "Software Installation", description: "", ref_id: 120},
			{ name: "Data Services", description: "", ref_id: 130},
			{ name: "Application Access", description: "", ref_id: 140},
			{ name: "Collaboration", description: "", ref_id: 150}
		]
	end
  end

  def self.hr_catalog_categories
    [
      { name: "Employee Benefits", description: "", ref_id: 110},
      { name: "Payroll", description: "", ref_id: 120},
      { name: "Employee Records and Documents", description: "", ref_id: 130},
      { name: "Employee Offboarding", description: "", ref_id: 140},
      { name: "Talent Management", description: "", ref_id: 150},
      { name: "Employee Relations", description: "", ref_id: 160},
      { name: "HR Applications", description: "", ref_id: 170},
    ]
  end

  def self.legal_catalog_categories
    [
      { name: "Legal Review - Customer Documents", description: "", ref_id: 110},
      { name: "Legal Review - Vendor Documents", description: "", ref_id: 120},
      { name: "New Legal Documents", description: "", ref_id: 130},
    ]
  end

  def self.finance_catalog_categories
		[
      { name: "Payroll Services", description: "", ref_id: 110},
      { name: "Reimbursements and Advances", description: "", ref_id: 120},
      { name: "Vendor Payments", description: "", ref_id: 130},
      { name: "Invoicing and Billing", description: "", ref_id: 140},
      { name: "Finance Applications", description: "", ref_id: 150}
    ]
  end

  def self.facilities_catalog_categories
		[
      { name: "Travel Desk", description: "", ref_id: 110},
      { name: "Workplace Access and Security", description: "", ref_id: 120},
      { name: "Workplace Services", description: "", ref_id: 130},
      { name: "Workplace Maintenance", description: "", ref_id: 140}
    ]
  end

  def self.all_purpose_catalog_categories
    [
        { name: "General", description: "", ref_id: 110}
    ]
  end

  def self.it_catalog_items
    catalog_items
  end

  def self.all_purpose_catalog_items
    [
      {name: "Email Marketing", category: "General", description: 'Request for email marketing', short_description: "Request for email marketing", icon_name: "email-marketing-new", attachment_visibility: "1", attachment_mandatory: "1"},
      {name: "Event Registration", category: "General", description: 'Request to process event registration', short_description: "Request to process event registration", icon_name: 'event-registration-new'},
      {name: "Update Webpage Content", category: "General", description: 'Request to update webpage content', short_description: "Request to update webpage content", icon_name: 'web-content'},
      {name: "Book Travel Accomodation", category: "General", description: 'Book Travel Accomodation', short_description: "Book Travel Accomodation", icon_name: 'book-accommodation-new'},
      {name: "Purchase New Office Desktop", category: "General",
        description: "<div class='fixture-sitem'>Request for a new desktop computer. <div><div>PRODUCT FEATURES</div>
											<p>Dell Inspiron i3646-1000BLK Desktop</p>
											<p>Intel Celeron J1800 Processor</p>
											<p>4GB DDR3</p>
											<p>500 GB 5400 rpm Hard Drive</p>
											<p>Windows 8.1</p></div></div>",
        short_description: "Request to be assigned a new desktop computer", cost: "299", cost_visibility: true, delivery_time: "48",
        delivery_time_visibility: true, quantity_visibility: true, icon_name: "desktop-new", ci_type: "Desktop", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] },
      {name: "Windows Laptop Request", category: "General",
        description: "<div class='fixture-sitem'>Windows Laptops are the corporate standard laptop for employees. Request for a
											new Windows laptop. <div>
											<div>PRODUCT FEATURES</div>
											<p>2.5 GHz Intel Core i5 Processor</p>
											<p>750 GB Hard Drive</p>
											<p>8 GB RAM</p>
											<p>Microsoft Windows 8</p>
											<p>Microsoft Office</p> </div></div>",
        short_description: "Request for a new Laptop", cost: "699", cost_visibility: true, delivery_time: "48",
        delivery_time_visibility: true, quantity_visibility: true, icon_name: "windows-laptop-new", ci_type: "Laptop", device_type_id: Itam::Constants::DEVICE_TYPES.second[:id] }
    ]
  end

  def self.hr_catalog_items
    [
      {name: "Benefits Enrollment", category: "Employee Benefits",
        description: "Enroll yourself and your family members in benefits plans",
        short_description: "Enroll yourself and your family members in benefits plans", icon_name:  "benefits-enrollment"},
      {name: "Benefits Change Request", category: "Employee Benefits",
        description: "Request a change to your benefits plans such as adding or modifying your beneficiaries",
        short_description: "Request a change to your benefits plans such as adding or modifying your beneficiaries", icon_name:  "benefit-change-request"},
      {name: "Financial Assistance", category: "Employee Benefits",
        description: "Request HR for financial assistance in the form of a soft loan",
        short_description: "Request HR for financial assistance in the form of a soft loan", icon_name:  "financial-assistance"},
      {name: "Domestic Relocation Assistance", category: "Employee Benefits", description: "Request for domestic relocation assistance",
        short_description: "Request for domestic relocation assistance", icon_name:  "domestic-relocation-assistance"},
      {name: "Work from Home", category: "Employee Benefits", description: "Request for approval to work from home",
        short_description: "Request for approval to work from home", icon_name:  "work-from-home"},
      {name: "Tuition Reimbursement", category: "Employee Benefits",
        description: "Submit a tuition reimbursement request",
        short_description: "Submit a tuition reimbursement request", icon_name:  "esm-tuition-reimbursement", attachment_visibility: '1'},

      {name: "HR Application Access", category: "HR Applications",
        description: "Request for access to an HR system used in the company",
        short_description: "Request for access to an HR system used in the company", icon_name:  "hr-application-access"},
      {name: "HR Application Support", category: "HR Applications",
        description: "Ask for help if you're facing a problem with an HR system used in the company",
        short_description: "Ask for help if you're facing a problem with an HR system used in the company", icon_name:  "hr-application-support"},

      {name: "Employment Verification Letter", category: "Employee Records and Documents",
        description: "Request HR to share your employment verification letter",
        short_description: "Request HR to share your employment verification letter", icon_name:  "esm-employment-verification"},
      {name: "Employee Status Change", category: "Employee Records and Documents",
        description: "Request HR to change the status of an employee",
        short_description: "Request HR to change the status of an employee", icon_name:  "employee-status-change"},
      {name: "Employee Travel Visa", category: "Employee Records and Documents",
        description: "Request HR to initiate the process for your work visa",
        short_description: "Request HR to initiate the process for your work visa", icon_name:  "employee-travel-visa"},
      {name: "Employee Information Update", category: "Employee Records and Documents",
        description: "Request HR to change your personal information in company records",
        short_description: "Request HR to change your personal information in company records", icon_name:  "employee-info-change", attachment_visibility: '1'},
      {name: "Employment Verification Letter for a Named Bank",
      	category: "Employee Records and Documents",
      	short_description: "Request HR to share your employment verification letter with a named Bank",
      	description: "Request HR to share your employment verification letter with a named Bank that you can provide.",
      	icon_name: "esm-employment-verification",
      	item_type: Catalog::ItemConstants::ITEM_TYPE[:document],
      	doc_template:
{
          "{{Todays Date}}": ["{{current_date}}", true],
          "{{Bank Name}}": ["{{custom_field.cf_bank_name}}", true],
          "{{Bank address line 1}}": ["{{custom_field.cf_bank_address_line_1}}", true],
          "{{Bank address line 2}}": ["{{custom_field.cf_bank_address_line_2}}", true],
          "{{Bank address line 3}}": ["{{custom_field.cf_bank_address_line_3}}", true],
          "{{Bank address line 4}}": ["{{custom_field.cf_bank_address_line_4}}", true],
          "{{Employee Name}}": ["{{requestor.name}}", true],
          "{{Employee's Name}}": ["{{requestor.name}}", true],
          "{{Job Title}}": ["", true],
          "{{Start Date}}": ["", true],
          "{{salary}}": ["", true],
          "{{Contact Number}}": ["", true]
        }
      },

      {name: "Harrasment/Disciplinary Incident", category: "Employee Relations",
        description: "File a complaint with HR regarding any harrasment/disciplinary incident",
        short_description: "File a complaint with HR regarding any harrasment/disciplinary incident", icon_name:  "harrasment-incident", attachment_visibility: '1'},

      {name: "Create a New Job Role", category: "Talent Management", description: "Request HR to open up a new job role in the company",
        short_description: "Request HR to open up a new job role in the company", icon_name:  "new-job-role"},
      {name: "New Hire Request", category: "Talent Management",
        description: "Request HR to hire a new candidate",
        short_description: "Request HR to hire a new candidate", icon_name:  "new-hire-request"},
      {name: "Internal Transfer", category: "Talent Management",
        description: "Request for internal transfer to another department or office location",
        short_description: "Request for internal transfer to another department or office location", icon_name:  "employee-internal-transfer"},

      {name: "Employee Offboarding", category: "Employee Offboarding",
        description: "Raise a request to offboard an employee",
        short_description: "Raise a request to offboard an employee", icon_name:  "esm-employee-offboarding"},
      {name: "Employee Termination", category: "Employee Offboarding",
        description: "Request HR to terminate an employee",
        short_description: "Request HR to terminate an employee", icon_name:  "esm-employee-termination"},

      {name: "Payroll Setup", category: "Payroll",
        description: "Request payroll setup for a new employee",
        short_description: "Request payroll setup for a new employee", icon_name:  "payroll-setup-esm"},
      {name: "Payroll Issues", category: "Payroll",
        description: "Ask for help if you're facing a payroll-related problem",
        short_description: "Ask for help if you're facing a payroll-related problem", icon_name:  "payroll-issues-esm"},
      {name: "Advance Payroll Request", category: "Payroll",
        description: "Request HR to pay your salary in advance",
        short_description: "Request HR to pay your salary in advance", icon_name:  "advance-payroll-request"},
      {name: "Direct Deposit", category: "Payroll",
        description: "Add or modify your direct deposit information",
        short_description: "Request HR to pay your salary in advance", icon_name:  "direct-deposit"},
      {name: "Remove from Payroll", category: "Payroll",
        description: "Request HR to remove an employee from payroll",
        short_description: "Request HR to remove an employee from payroll", icon_name:  "remove-from-payroll-esm"},
      {name: "Exit Interview", category: "Employee Offboarding",
				description: "Request for exit interview",
				short_description: "Request for exit interview", icon_name:  "exit-interview-new"},
    ]
  end

  def self.legal_catalog_items
    [
      {name: "Non-Disclosure Agreement Review (Customer)", category: "Legal Review - Customer Documents", description: "Request the legal team to review an NDA being signed with a customer", short_description: "Request the legal team to review a customer's NDA", icon_name: "nda-request", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Proof of Concept Agreement Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to our POC agreement. The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to our POC agreement", icon_name: "proof-of-concept-customer", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Master Services Agreement Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to our MSA. The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to our MSA", icon_name: "master-services-agreement-customer", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Amendment/Addendum (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed an amendment/addendum to an agreement. The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed an amendment/addendum to an agreement", icon_name: "addendum-customer", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Service Order Form/Change Order Form Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to our SOF/COF.  The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to our SOF/COF", icon_name: "service-order-form-customer", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Statement of Work Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to our SOW.  The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to our SOW", icon_name: "statement-of-work-customer", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Online Terms Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to our online terms.  The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to our online terms", icon_name: "online-terms-review-customer"},
			{name: "Purchase Order T&Cs - Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to our PO T&C. The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to our PO T&C", icon_name: "purchase-order-customer", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Data Protection Addendum Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to our DPA.  The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to our DPA.", icon_name: "data-protection-addendum-customer", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "End User License Agreement Review (Customer)", category: "Legal Review - Customer Documents", description: "Request for legal review if a customer has proposed a change to the EULA's legal terms. The legal team will review the document and suggest if any changes are required before approving the new terms.", short_description: "Request for legal review if a customer has proposed a change to the EULA's legal terms", icon_name: "end-user-license-agreement", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Non-Disclosure Agreement Review (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review an NDA being signed with a vendor", short_description: "Request the legal team to review a vendor's NDA", icon_name: "nda-request", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Proof of Concept Agreement Review (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review a vendor's POC agreement", short_description: "Request the legal team to review a vendor's POC agreement", icon_name: "proof-of-concept-vendor", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Master Services Agreement Review (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review a vendor's MSA", short_description: "Request the legal team to review a vendor's MSA", icon_name: "master-services-agreement-vendor", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Amendment/Addendum (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review a vendor's addendum/amendment to an agreement", short_description: "Request the legal team to review a vendor's addendum/amendment to an agreement", icon_name: "addendum-vendor", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Service Order Form/Change Order Form Review (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review a vendor's SOF/COF", short_description: "Request the legal team to review a vendor's SOF/COF", icon_name: "order-form-vendor", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Statement of Work Review (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review a vendor's SOW", short_description: "Request the legal team to review a vendor's SOW", icon_name: "sow-vendor", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Online Terms - Review (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review a vendor's online terms", short_description: "Request the legal team to review a vendor's online terms", icon_name: "online-terms-review-vendor", attachment_visibility: "1"},
			{name: "Data Protection Addendum Review (Vendor)", category: "Legal Review - Vendor Documents", description: "Request the legal team to review a vendor's DPA", short_description: "Request the legal team to review a vendor's DPA", icon_name: "data-protection-vendor", attachment_visibility: "1", attachment_mandatory: "1"},
			{name: "Contract Queries/Advisory (Vendor)", category: "Legal Review - Vendor Documents", description: "Request for help if you're facing an issue with a vendor's contract", short_description: "Request for help if you're facing an issue with a vendor's contract", icon_name: "advisory-vendor", attachment_visibility: "1"},
			{name: "NDA Request", category: "New Legal Documents", description: "Request the legal team to draft a Non-Disclosure Agreement (NDA)", short_description: "Request the legal team to draft a Non-Disclosure Agreement (NDA)", icon_name: "nda-request", attachment_visibility: "1"},
			{name: "MOU Request", category: "New Legal Documents", description: "Request the legal team to draft a Memorandum of Understanding (MOU)", short_description: "Request the legal team to draft a Memorandum of Understanding (MOU)", icon_name: "mou-request"},
    ]
 end

  def self.finance_catalog_items
	[
      {name: "Payroll Setup", category: "Payroll Services", description: "Request payroll setup for a new employee",
        short_description: "Request payroll setup for a new employee", icon_name: "payroll-setup-esm", attachment_visibility: '1'},
      {name: "Payroll Issues", category: "Payroll Services", description: "Ask for help if you're facing a payroll-related problem",
        short_description: "Ask for help if you're facing a payroll-related problem", icon_name: "payroll-issues-esm"},
      {name: "Remove from Payroll", category: "Payroll Services", description: "Request to remove an employee from payroll",
        short_description: "Request to remove an employee from payroll", icon_name: "remove-from-payroll-esm"},
      {name: "Advance Payroll Request", category: "Payroll Services", description: "Request to pay your salary in advance",
        short_description: "Request to pay your salary in advance", icon_name: "advance-payroll-request"},
      {name: "Direct Deposit", category: "Payroll Services", description: "Add or modify your direct deposit information",
        short_description: "Add or modify your direct deposit information", icon_name: "direct-deposit"},
      {name: "Tax-related Inquiry", category: "Payroll Services", short_description: "Ask any tax-related question to finance", description: "Ask any tax-related question to finance", icon_name: "tax-inquiries"},
      {name: "Employment and Salary Details for a Named Bank",
      	category: "Payroll Services",
      	short_description: "Employment and Salary details for a named bank",
      	description: "Request for the Finance team to supply your employment and salary details for a named bank that you can input as part of the request",
      	icon_name: "tax-inquiries",
      	item_type: Catalog::ItemConstants::ITEM_TYPE[:document],
      	doc_template:
{
          "{{Todays Date}}": ["{{current_date}}", true],
          "{{Bank Name}}": ["{{custom_field.cf_bank_name}}", true],
          "{{Bank address line 1}}": ["{{custom_field.cf_bank_address_line_1}}", true],
          "{{Bank address line 2}}": ["{{custom_field.cf_bank_address_line_2}}", true],
          "{{Bank address line 3}}": ["{{custom_field.cf_bank_address_line_3}}", true],
          "{{Bank address line 4}}": ["{{custom_field.cf_bank_address_line_4}}", true],
          "{{Employee Name}}": ["{{requestor.name}}", true],
          "{{Employee's Name}}": ["{{requestor.name}}", true],
          "{{Job Title}}": ["", true],
          "{{Start Date}}": ["", true],
          "{{salary}}": ["", true],
          "{{Contact Number}}": ["", true]
        }
      },

      {name: "Customer Refund", category: 'Invoicing and Billing', description: "Request to refund money to a customer",
        short_description: "Request to refund money to a customer", icon_name: "customer-refund"},
      {name: "Credit Note Request", category: "Invoicing and Billing", short_description: "Request to refund credits to a customer", description: "Request to refund credits to a customer", icon_name: "credit-note", attachment_visibility: '1'},
      {name: "Invoice Request", category: "Invoicing and Billing", short_description: "Request to raise an invoice and send it to a customer", description: "Request to raise an invoice and send it to a customer", icon_name: "invoice-request", attachment_visibility: '1'},
      {name: "Invoice Problems", category: "Invoicing and Billing", short_description: "Ask for help if any customer is facing an invoice-related problem", description: "Ask for help if any customer is facing an invoice-related problem", icon_name: "invoice-problem"},

      {name: "Vendor Registration", category: "Vendor Payments", short_description: "Submit vendor's details for registration in the system", description: "Submit vendor's details for registration in the system", icon_name: "vendor-registration", attachment_visibility: '1'},
      {name: "Change Vendor Details", category: "Vendor Payments", short_description: "Request to change vendor details", description: "Request to change vendor details", icon_name: "change-vendor-details"},
      {name: "Vendor Payment Problem", category: "Vendor Payments", short_description: "Request the finance team to resolve a vendor payment issue", description: "Request the finance team to resolve a vendor payment issue", icon_name: "vendor-payment-inquiry", attachment_visibility: '1'},
      {name: "Vendor Payment Request", category: "Vendor Payments", short_description: "Request to make payment to a vendor", description: "Request to make payment to a vendor", icon_name: "vendor-payment-request", attachment_visibility: '1'},

      {name: "Benefits Reimbursement", category: "Reimbursements and Advances", short_description: "Submit a reimbursement request for benefits provided by the company", description: "Submit a reimbursement request for benefits provided by the company", icon_name: "benefits-reimbursement", attachment_visibility: '1'},
      {name: "Tuition Reimbursement", category: "Reimbursements and Advances", short_description: "Submit a tuition reimbursement request", description: "Submit a tuition reimbursement request", icon_name: "tuition-reimbursement", attachment_visibility: '1'},
      {name: "Expense Claims", category: "Reimbursements and Advances", short_description: "Submit an expense claim to get reimbursement", description: "Submit an expense claim to get reimbursement", icon_name: "expense-claims",  attachment_visibility: '1'},
      {name: "Corporate Credit Card", category: "Reimbursements and Advances", short_description: "Submit a request for receiving a corporate credit card to pay for work-related expenses", description: "Submit a request for receiving a corporate credit card to pay for work-related expenses", icon_name: "corporate-credit-card"},
	  {name: "Advance Cash Request", category: "Reimbursements and Advances", short_description: "Submit a request for obtaining advance cash for work-related expenses", description: "Submit a request for obtaining advance cash for work-related expenses", icon_name: "advance-cash-approval"},

      {name: "Finance Application Access", category: "Finance Applications", short_description: "Request for access to an finance application used in the company", description: "Request for access to an finance application used in the company", icon_name: "finance-applications-access"},
      {name: "Finance Application Support", category: "Finance Applications", short_description: "Ask for help if you're facing a problem with a finance application used in the company", description: "Ask for help if you're facing a problem with a finance application used in the company", icon_name: "finance-applications-support"}
    ]
  end

  def self.facilities_catalog_items
		[
      {name: "Book Accommodation", category: "Travel Desk", description: "Request to book accommodation",
        short_description: "Request to book accommodation", icon_name:  "book-accommodation-new"},
      {name: "Employee Travel", category: "Travel Desk", short_description: "Request to process employee travel", description: "Request to process employee travel", icon_name: "employee-travel-new"},
      {name: "Book Flight Tickets", category: "Travel Desk", short_description: "Request to process employee travel", description: "Request to process employee travel", icon_name: "book-flight-tickets-new"},
      {name: "Car Rental", category: "Travel Desk", short_description: "Request for car rental service", description: "Request for car rental service", icon_name: "car-rental-new"},

      {name: "Visitor Access Card", category: "Workplace Access and Security", short_description: "Request for visitor access card ", description: "Request for visitor access card ", icon_name: "guest-access-card"},
      {name: "Weekend Office Access", category: "Workplace Access and Security", short_description: "Request for office access during the weekend", description: "Request for office access during the weekend", icon_name: "weekend-office-access"},
      {name: "Security Camera Footage Access", category: "Workplace Access and Security", short_description: "Request for access to office security camera footage", description: "Request for access to office security camera footage", icon_name: "camera-footage-access"},

      {name: "Furniture and Equipment Issues", category: "Workplace Maintenance", short_description: "Request to fix any furniture, fixture or office equipment", description: "Request to fix any furniture, fixture or office equipment", icon_name: "furniture-and-equipment-issues"},
      {name: "Plumbing, Fire Safety and Electrical Issues", category: "Workplace Maintenance", short_description: "Request to fix plumbing, fire supression or electrical  issues", description: "Request to fix plumbing, fire supression or electrical  issues", icon_name: "plumbing-fire-issues"},
      {name: "Elevator Issues", category: "Workplace Maintenance", short_description: "Request to fix elevator related issues", description: "Request to fix elevator related issues", icon_name: "elevator-issue"},
      {name: "Grounds Maintenance Issues", category: "Workplace Maintenance", short_description: "Request to fix grounds maintenance related issues", description: "Request to fix grounds maintenance related issues", icon_name: "grounds-maintanance"},
      {name: "Cleaning Services", category: "Workplace Maintenance", short_description: "Request for cleaning related services in the office", description: "Request for cleaning related services in the office", icon_name: "cleaning-service"},
      {name: "Pest Control", category: "Workplace Maintenance", short_description: "Request for pest control in the facilities", description: "Request for pest control in the facilities", icon_name: "pest-control", attachment_visibility: "1"},
      {name: "General Maintenance Requests", category: "Workplace Maintenance", short_description: "Report any maintenance-related issue in the facilities", description: "Report any maintenance-related issue in the facilities", icon_name: "maintainance-request", attachment_visibility: '1'},

      {name: "Business Cards", category: "Workplace Services", short_description: "Request to print new business cards", description: "Request to print new business cards", icon_name: "business-card-request"},
      {name: "Office Supplies", category: "Workplace Services", short_description: "Request for office supplies", description: "Request for office supplies", icon_name: 'office-supplies-new'},
      {name: "Equipment Request", category: "Workplace Services", short_description: "Request for new equipment in the facilities", description: "Request for new equipment in the facilities", icon_name: "equipment-request"},
      {name: "Catering", category: "Workplace Services", short_description: "Request for catering for an office event", description: "Request for catering for an office event", icon_name: "catering-request"},
      {name: "Event Setup", category: "Workplace Services", short_description: "Request for event setup assistance", description: "Request for event setup assistance", icon_name: "event-setup"},
      {name: "Audio/Video", category: "Workplace Services", short_description: "Request to record audio/video for an event", description: "Request to record audio/video for an event", icon_name: "audio-video-request"},
      {name: "Cubicle/Desk Move", category: "Workplace Services", short_description: "Request to move your cubicle/desk in the office", description: "Request to move your cubicle/desk in the office", icon_name: "cubical-office"},
      {name: "Employee Swag", category: "Workplace Services", short_description: "Request for swag for employees or customers", description: "Request for swag for employees or customers", icon_name: "employee-swag", attachment_visibility: '1'},
      {name: "Parking Permit", category: "Workplace Services", short_description: "Request for a parking permit ", description: "Request for a parking permit ", icon_name: "parking-permit-new"},
      {name: "Workstation Setup", category: "Workplace Services", short_description: "Request to setup a workstation", description: "Request to setup a workstation", icon_name: "workstation-setup-new"},
      {name: "Office Furniture Request", category: "Workplace Services", short_description: "Request for new furniture in the facilities", description: "Request for new furniture in the facilities", icon_name: "office-furniture-request"},
      {name: "Book a Meeting Room", category: "Workplace Services", short_description: "Request to reserve a meeting room", description: "Request to reserve a meeting room", icon_name: "meeting-room-new"},
      {name: "Food & Beverage Issues", category: "Workplace Services", short_description: "Request to resolve any food and beverage related issues", description: "Request to resolve any food and beverage related issues", icon_name: "food-issue"}
    ]
  end

  def self.it_catalog_item_fields
    [
      {name: "Employee Name", label: "Employee Name", description: "", item: "Password Reset", column_name: "string_ri_01", field_type: "custom_multi_lookup", col_type: "multi_lookup", field_options: data_source_field_option, position: 1, visible_in_portal: 1},
      {name: "To Which Application Service?", label: "Application", description: "", item: "Password Reset", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["CRM"], ["Email"], ["Active Directory Login"]], position: 2, visible_in_portal: 1},

      {name: "When do you need this service?", label: "When do you need this service?", description: "", item: "New CRM Account", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "custom_date", position: 1, visible_in_portal: 1},

      {name: "Source Location", label: "Source Location", description: "", item: "File restore", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1},
      {name: "Target Location", label: "Target Location", description: "", item: "File restore", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1},
      {name: "When do you want to Restore?", label: "When do you want to Restore?", description: "", item: "File restore", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1},

      {name: "Database Name", label: "Database Name", description: "", item: "Data Backup", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1},
      {name: "Backup time", label: "Backup time", description: "", item: "Data Backup", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1},

      {name: "Memory", label: "Memory", description: "", item: "Office Desktop", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [["4 GB"], ["8 GB"]], position: 1, visible_in_portal: 1},
      {name: "Disk Space", label: "Disk Space", description: "", item: "Office Desktop", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["250 GB"], ["500 GB"]], position: 2, visible_in_portal: 1},

      {name: "Employee Name", label: "Employee Name", description: "", item: "Recover Company Assets", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
      {name: "Employee ID", label: "Employee ID", description: "", item: "Recover Company Assets", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
      {name: "Laptop", label: "Laptop", description: "", item: "Recover Company Assets", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 3, visible_in_portal: 1},
      {name: "Keyboard", label: "Keyboard", description: "", item: "Recover Company Assets", column_name: "boolean_ri_02", field_type: "custom_checkbox", col_type: "checkbox", position: 4, visible_in_portal: 1},
      {name: "ID Card", label: "ID Card", description: "", item: "Recover Company Assets", column_name: "boolean_ri_03", field_type: "custom_checkbox", col_type: "checkbox", position: 5, visible_in_portal: 1},
      {name: "Phone", label: "Phone", description: "", item: "Recover Company Assets", column_name: "boolean_ri_04", field_type: "custom_checkbox", col_type: "checkbox", position: 6, visible_in_portal: 1},
      {name: "Mobile ", label: "Mobile ", description: "", item: "Recover Company Assets", column_name: "boolean_ri_05", field_type: "custom_checkbox", col_type: "checkbox", position: 7, visible_in_portal: 1},
      {name: "Other", label: "Other", item: "Recover Company Assets", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 8, visible_in_portal: 1},

      {name: "Employee name(s)", label: "Employee name(s)", description: "", item: "Legal Hold Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
      {name: "Reason for placing a Legal Hold", label: "Reason for placing a Legal Hold", description: "", item: "Legal Hold Request", column_name: "string_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
      {name: "Content on which Legal Hold is to be placed", label: "Content on which Legal Hold is to be placed", description: "", item: "Legal Hold Request", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
      {name: "Hold to Date", label: "Hold to Date", description: "", item: "Legal Hold Request", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "custom_date", position: 4, visible_in_portal: 1, required: true},
      {name: "Any additional details ", label: "Any additional details ", description: "", item: "Legal Hold Request", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1},

      {name: "Employee Name", label: "Employee Name", description: "", item: "Revoke Application Access", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Employee ID", label: "Employee ID", description: "", item: "Revoke Application Access", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Applications ", label: "Applications ", description: "", item: "Revoke Application Access", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", position: 3, choices: [["GitHub"], ["Google Analytics"]], visible_in_portal: 1, required: true},
			{name: "Email", label: "Email", description: "", item: "Revoke Application Access", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},

			{label: "&lt;p&gt;&lt;b&gt;Please an select appropriate role based on the following criteria:&lt;/b&gt;&lt;/p&gt;&lt;p&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;b&gt;Full Member&lt;/b&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;Need access to basic Slack features across the Workspace.&lt;/span&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;&lt;b&gt;Multi-Channel Guest&lt;/b&gt;&lt;/span&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;Need access only to specific channels assigned.&lt;/p&gt;&lt;p&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;&lt;b&gt;Single-Channel Guest&lt;/b&gt;&lt;/span&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;Need access only to one specific channel.&lt;/span&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;&lt;b&gt;Channel Manager&lt;/b&gt;&lt;/span&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;Need to perform administrative actions on channels assigned.&lt;/span&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;&lt;b&gt;Workspace Admin&lt;/b&gt;&lt;/span&gt;&lt;br&gt;&lt;/p&gt;&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;Need to help manage members and perform other administrative tasks across the Workspace.&lt;/span&gt;&lt;br&gt;&lt;/p&gt;", item: "Slack", field_options: { visible_in_portal: true, visible_in_agent_portal: true, content_name: "User Type Description", displayed_to_requester: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false}, visible: true, required_for_closure: false, field_type: "custom_static_rich_text", visible_in_portal: 1},
			{name: "Role", label: "Role", custom: true, placeholder: "", required: false, visible_in_portal: 1, field_options: {visible_in_portal: true, visible_in_agent_portal: true, content_name: "", displayed_to_requester: true, requester_can_edit: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false, isSection: true, section_info: "[{\"sectionFields\":[\"#{SecureRandom.hex(16)}\"],\"sectionChoices\":[\"Multi-Channel Guest\",\"Channel Manager\"]},{\"sectionFields\":[\"#{SecureRandom.hex(16)}\"],\"sectionChoices\":[\"Single-Channel Guest\"]}]"}, visible: true, required_for_closure: false, id: nil, choices: [[["Full Member"], ["Multi-Channel Guest"], ["Single-Channel Guest"], ["Channel Manager"], ["Workspace Admin"]]], field_type: 'custom_dropdown', type: 1003, fields: [{label: "Channels", custom: true, placeholder: "Provide names of the requested channels", required: false, field_options: {visible_in_portal: true, visible_in_agent_portal: true, bot_question: "", content_name: "", displayed_to_requester: true, requester_can_edit: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false}, visible: true, required_for_closure: false, id: ["Multi-Channel Guest", "Channel Manager"], choices: [], field_type: "custom_paragraph", type: 1008, fields: [], position: 0}, {label: "Channel", custom: true, placeholder: "Provide name of requested channel", required: false, field_options: {visible_in_portal: true, visible_in_agent_portal: true, bot_question: "", content_name: "", displayed_to_requester: true, requester_can_edit: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false}, visible: true, required_for_closure: false, id: ["Single-Channel Guest"], choices: [], field_type: "custom_text", type: 1001, fields: [], position: 1}], parent_id: nil, item: "Slack"},

			{label: "Please select the user type based on the following criteria, and provide business justification if requesting a Licensed account.&lt;div&gt;&lt;br&gt;&lt;/div&gt;&lt;div&gt;&lt;b&gt;Basic&lt;/b&gt;&lt;/div&gt;&lt;div&gt;&lt;ul&gt;&lt;li&gt;Can host meetings with up to 100 participants&lt;/li&gt;&lt;li&gt;Meetings are limited to 40-minutes&lt;/li&gt;&lt;/ul&gt;&lt;/div&gt;&lt;div&gt;&lt;br&gt;&lt;/div&gt;&lt;div&gt;&lt;b&gt;Licensed&lt;/b&gt;&lt;/div&gt;&lt;div&gt;&lt;ul&gt;&lt;li&gt;Unlimited meetings&lt;/li&gt;&lt;li&gt;Customized Personal Meeting ID&lt;/li&gt;&lt;li&gt;Need the ability to record Zoom cloud&lt;/li&gt;&lt;li&gt;Can be an alternative host&lt;/li&gt;&lt;li&gt;Can assign others to schedule and schedule on behalf of&lt;/li&gt;&lt;/ul&gt;&lt;/div&gt;&lt;div&gt;&lt;br&gt;&lt;/div&gt;", item: "Zoom", field_options: { visible_in_portal: true, visible_in_agent_portal: true, content_name: "User Type Description", displayed_to_requester: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false}, visible: true, required_for_closure: false, field_type: "custom_static_rich_text", visible_in_portal: 1},
			{name: "User Type", label: "User Type", custom: true, placeholder: "", required: false, visible_in_portal: 1, field_options: {visible_in_portal: true, visible_in_agent_portal: false, content_name: "", displayed_to_requester: true, requester_can_edit: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false, isSection: true, section_info: "[{\"sectionFields\":[\"#{SecureRandom.hex(16)}\"],\"sectionChoices\":[\"Licensed\"]}]"}, visible: true, required_for_closure: false, id: nil, choices: [["Basic"], ["Licensed"]], field_type: "custom_dropdown", type: 1003, fields: [{label: "Business Justification: ", custom: true, placeholder: "", required: false, field_options: {visible_in_portal: true, visible_in_agent_portal: true, bot_question: "", content_name: "", displayed_to_requester: true, requester_can_edit: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false}, visible: true, required_for_closure: false, id: ["Licensed"], choices: [], field_type: "custom_paragraph", type: 1008, fields: [], position: 0}], parent_id: nil, item: "Zoom"},

			{label: "&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-size: 14px;&#34;&gt;&lt;span style&#61;&#34;font-size: 12pt; font-family: Roboto, sans-serif;&#34;&gt;&lt;span style&#61;&#34;font-weight: 600;&#34;&gt;Please select the user access you will required based on the options below.&amp;nbsp;&lt;/span&gt;&lt;/span&gt;&lt;/span&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-size: 16px; font-weight: 600;&#34;&gt;Workspace owners:&lt;/span&gt;&lt;span style&#61;&#34;font-size: 16px;&#34;&gt;&amp;nbsp;&lt;/span&gt;&lt;span style&#61;&#34;font-size: 16px;&#34;&gt;Admins who can manage workspace settings, delete a workspace, and manage fellow admins, members, and guests.&lt;/span&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-size: 16px;&#34;&gt;&lt;span style&#61;&#34;font-weight: 600;&#34;&gt;Members:&lt;/span&gt;&amp;nbsp;People on your team who can create and edit Notion pages, but not edit settings.&lt;/span&gt;&lt;/p&gt;", item: "Notion", field_options: { visible_in_portal: true, visible_in_agent_portal: true, content_name: "User Type Description", displayed_to_requester: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false}, visible: true, required_for_closure: false, field_type: "custom_static_rich_text", visible_in_portal: 1},
			{name: "Select User Type", label: "Select User Type", description: "", item: "Notion", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 2, choices: [["Workspace Admin"], ["Member"]], visible_in_portal: 1},

			{label: "&lt;p&gt;&lt;span style&#61;&#34;&#34;&gt;\n&lt;/span&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-size: 14px;&#34;&gt;&lt;span style&#61;&#34;font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;Please select the level of access required based on the following.&lt;/span&gt;&lt;/span&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-weight: 700; font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;Editor:&lt;/span&gt;&lt;span style&#61;&#34;font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;&amp;nbsp;An editor has full read/write access to a folder or file. Once invited to a folder or file, the editor is able to view, download, upload, edit, delete, copy, move, rename, generate and edit shared links, make comments, assign tasks, create tags, and invite/remove collaborators.&lt;/span&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-weight: 700; font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;Viewer:&lt;/span&gt;&lt;span style&#61;&#34;font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;&amp;nbsp;A viewer has read access to a folder or file. Once invited to a folder, the viewer is able to preview, download, make comments, and generate shared links.&lt;/span&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-weight: 700; font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;Uploader:&lt;/span&gt;&lt;span style&#61;&#34;font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;&amp;nbsp;An uploader has limited write access. The uploader is able only to upload and see the names of the items in a folder.&lt;/span&gt;&lt;/p&gt;&lt;p dir&#61;&#34;ltr&#34; style&#61;&#34;&#34;&gt;&lt;span style&#61;&#34;font-weight: 700; font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;Co-owner:&lt;/span&gt;&lt;span style&#61;&#34;font-size: 11pt; font-family: Arial, sans-serif; color: rgb(0, 0, 0);&#34;&gt;&amp;nbsp;A Co-owner has all of the functional read/write access that an editor does.&amp;nbsp; This permission level has the added ability of being able to change some advanced folder settings.&amp;nbsp;&lt;/span&gt;&lt;/p&gt;", item: "Box", field_options: { visible_in_portal: true, visible_in_agent_portal: true, content_name: "User Type Description", displayed_to_requester: true, pdf: true, visible_in_public: false, required_for_create: false, required_for_closure: false}, visible: true, required_for_closure: false, field_type: "custom_static_rich_text", visible_in_portal: 1},
			{name: "Access Type", label: "Access Type", description: "", item: "Box", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 2, choices: [["Editor"], ["Viewer"], ["Uploader"], ["Co-owner"]], visible_in_portal: 1}
    ]
  end

  def self.hr_catalog_item_fields
    [
		{name: "Employee Name", label: "Employee Name", description: "", item: "Exit Interview", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
		{name: "Last Date", label: "Last Date", description: "", item: "Exit Interview", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},

		{name: "National identification number", label: "National identification number", description: "", item: "Benefits Enrollment", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
		{name: "Benefit type", label: "Benefit type", description: "", item: "Benefits Enrollment", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", position: 2, choices: [["Health Insurance"], ["Life Insurance"], ["Retirement Plan"]], visible_in_portal: 1, required: true},
		{name: "Any additional details", label: "Any additional details", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: false, item: "Benefits Enrollment"},

		{name: "Enrolled benefit type", label: "Enrolled benefit type", description: "", item: "Benefits Change Request", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, choices: [["Health Insurance"], ["Life Insurance"], ["Retirement Plan"]], visible_in_portal: 1, required: true},
		{name: "What do you want to do?", label: "What do you want to do?", description: "", item: "Benefits Change Request", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", position: 2, choices: [["Add/Modify Beneficiary"], ["Remove Beneficiary"], ["De-enroll from a plan"], ["Other"]], visible_in_portal: 1, required: true},
		{name: "Any additional details", label: "Any additional details", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: false, item: "Benefits Change Request"},

		{name: "Purpose", label: "Purpose", description: "", item: "Employment Verification Letter", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, choices: [["Loan"], ["Mortgage"], ["Visa"], ["Rental Accommodation"]], visible_in_portal: 1, required: true},
		{name: "Is your address required to be added to the letter?", label: "Is your address required to be added to the letter?", description: "", item: "Employment Verification Letter", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", position: 2, choices: %w(Yes No), visible_in_portal: 1, required: true},

		{name: "Bank Name", label: "Bank Name", description: "", item: "Employment Verification Letter for a Named Bank", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: false},
		{name: "Bank Address line 1", label: "Bank Address line 1", description: "", item: "Employment Verification Letter for a Named Bank", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: false},
		{name: "Bank Address line 2", label: "Bank Address line 2", description: "", item: "Employment Verification Letter for a Named Bank", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: false},
		{name: "Bank Address line 3", label: "Bank Address line 3", description: "", item: "Employment Verification Letter for a Named Bank", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: false},
		{name: "Bank Address line 4", label: "Bank Address line 4", description: "", item: "Employment Verification Letter for a Named Bank", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: false},
		{name: "Additional Comments", label: "Additional Comments", item: "Employment Verification Letter for a Named Bank", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 6, visible_in_portal: 1, required: false},

		{name: "Employee Name", label: "Employee Name", description: "", item: "Payroll Setup", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
		{name: "Employee ID", label: "Employee ID", description: "", item: "Payroll Setup", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
		{name: "Employee type", label: "Employee type", description: "", item: "Payroll Setup", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Permanent"], ["Temporary"], ["Intern"]], position: 3, visible_in_portal: 1},
		{name: "Type of wage", label: "Type of wage", description: "", item: "Payroll Setup", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Hourly"], ["Daily"], ["Monthly"]], position: 4, visible_in_portal: 1},
		{name: "Wage Rate/Salary", label: "Wage Rate/Salary", description: "", item: "Payroll Setup", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true},
		{name: "Set up direct deposit", label: "Set up direct deposit", description: "", item: "Payroll Setup", column_name: "string_ri_06", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Yes"], ["No"]], position: 6, visible_in_portal: 1},

		{name: "Program name", label: "Program name", column_name: "string_ri_01", field_type: "custom_text", col_type: "custom_text", position: 2, visible_in_portal: 1, required: true, item: "Tuition Reimbursement"},
		{name: "Reason for taking this course", label: "Reason for taking this course", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Tuition Reimbursement", placeholder: 'How will taking this course improve your skills?'},
		{name: "Tuition fees", label: "Tuition fees", column_name: "string_ri_02", field_type: "custom_text", col_type: "custom_text", position: 4, visible_in_portal: 1, required: true, item: "Tuition Reimbursement"},
		{name: "Credit hours", label: "Credit hours", column_name: "string_ri_03", field_type: "custom_text", col_type: "custom_text", position: 5, visible_in_portal: 1, required: false, item: "Tuition Reimbursement"},
		{name: "Course start date", label: "Course start date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: false, item: "Tuition Reimbursement", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "Course end date", label: "Course end date", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 7, visible_in_portal: 1, required: false, item: "Tuition Reimbursement", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "I have attached the fee receipts for this course", label: "I have attached the fee receipts for this course", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 8, visible_in_portal: 1, required: false, item: "Tuition Reimbursement"},
		{name: "Loan amount required", label: "Loan amount required", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 1, visible_in_portal: 1, required: true, item: "Financial Assistance"},
		{name: "Duration of the loan (in months)", label: "Duration of the loan (in months)", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 2, visible_in_portal: 1, required: true, choices: %w(1 2 3 4 5 6 7 8 9 10 11 12) , item: "Financial Assistance"},
		{name: "Purpose", label: "Purpose", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Financial Assistance"},
		{name: "Select HR application", label: "Select HR application", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: ['Workday', 'ADP', 'First Advantage', 'CIC Plus'] , item: "HR Application Access"},
		{name: "Type of access", label: "Type of access", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", position: 2, visible_in_portal: 1, required: true, choices: %w[Viewer Manager Administrator] , item: "HR Application Access"},
		{name: "Purpose", label: "Purpose", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "HR Application Access"},
		{name: "Select HR application", label: "Select HR application", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: ['Workday', 'ADP', 'First Advantage', 'CIC Plus'] , item: "HR Application Support"},
		{name: "What do you need support with?", label: "What do you need support with?", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true, item: "HR Application Support"},

		{name: "Travel from", label: "Travel from", column_name: "string_ri_02", field_type: "custom_text", col_type: "custom_text", position: 1, visible_in_portal: 1, required: true, item: "Employee Travel Visa"},
		{name: "Travel to", label: "Travel to", column_name: "string_ri_03", field_type: "custom_text", col_type: "custom_text", position: 2, visible_in_portal: 1, required: true, item: "Employee Travel Visa"},
		{name: "Travel start date", label: "Travel start date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, item: "Employee Travel Visa", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "Travel end date", label: "Travel end date", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true, item: "Employee Travel Visa", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "Are you travelling to multiple countries during your trip?", label: "Are you travelling to multiple countries during your trip?", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", position: 5, visible_in_portal: 1, required: true, choices: %w(yes no) , item: "Employee Travel Visa"},

		{name: "New office location", label: "New office location", column_name: "string_ri_01", field_type: "custom_text", col_type: "custom_text", position: 1, visible_in_portal: 1, required: true, item: "Domestic Relocation Assistance"},
		{name: "Relocation date", label: "Relocation date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1, required: true, item: "Domestic Relocation Assistance", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "Relocation assistance amount", label: "Relocation assistance amount", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 3, visible_in_portal: 1, required: false, item: "Domestic Relocation Assistance"},
		{name: "Reason for relocation", label: "Reason for relocation", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1, required: true, item: "Domestic Relocation Assistance"},
		{name: "Please share the names of the employees who have allegedly harrased you", label: "Please share the names of the employees who have allegedly harrased you", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 1, visible_in_portal: 1, required: true, item: "Harrasment/Disciplinary Incident"},
		{name: "Incident details", label: "Incident details", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "custom_paragraph", position: 2, visible_in_portal: 1, required: true, item: "Harrasment/Disciplinary Incident", placeholder: "Please share what happened along with details of date, time, location and witnesses (if any)"},
		{name: "Are there any proofs of the incident?", label: "Are there any proofs of the incident?", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 3, visible_in_portal: 1, required: true, item: "Harrasment/Disciplinary Incident", choices: %w(yes no)},
		{name: "Have you informed any other employee about this?", label: "Have you informed any other employee about this?", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true, item: "Harrasment/Disciplinary Incident"},
		{name: "I certify that the information I have provided is true and correct", label: "I certify that the information I have provided is true and correct", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 5, visible_in_portal: 1, required: false, item: "Harrasment/Disciplinary Incident"},
		{name: "University/College/Institution name", label: "University/College/Institution name", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true, item: "Tuition Reimbursement"},

		{name: "What do you want to do?", label: "What do you want to do?", description: "", item: "Direct Deposit", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: [['Set up direct deposit'], ['Update bank details']]},
		{name: "Account holder's name", label: "Account holder's name", description: "", item: "Direct Deposit", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
		{name: "Bank name", label: "Bank name", description: "", item: "Direct Deposit", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
		{name: "Account number", label: "Account number", description: "", item: "Direct Deposit", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
		{name: "Routing number", label: "Routing number", description: "", item: "Direct Deposit", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true},

		{name: "Amount required", label: "Amount required", description: "", item: "Advance Payroll Request", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 1, visible_in_portal: 1, required: true},
		{name: "Reason", label: "Reason", description: "", item: "Advance Payroll Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
		{name: "How would you like to repay the advance?", label: "How would you like to repay the advance?", description: "", item: "Advance Payroll Request", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 3, visible_in_portal: 1, required: true, choices: [["Lump-sum deduction from the next paycheck"], ["Equal deductions from the upcoming paychecks"]] },
		{name: "I authorize the company to deduct any unpaid advances from the salary owed to me if I terminate my employment before complete repayment", label: "I authorize the company to deduct any unpaid advances from the salary owed to me if I terminate my employment before complete repayment", description: "", item: "Advance Payroll Request", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 4, visible_in_portal: 1},
		{name: "I authorize the payroll team to deduct any tax applicable for the advance amount", label: "I authorize the payroll team to deduct any tax applicable for the advance amount", description: "", item: "Advance Payroll Request", column_name: "boolean_ri_02", field_type: "custom_checkbox", col_type: "checkbox", position: 5, visible_in_portal: 1},

		{name: "Type of personal information", label: "Type of personal information", description: "", item: "Employee Information Update", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: ['Name', 'Pronouns', 'Gender', 'Address', 'Phone Number', 'Emergency Contact Information'] },
		{name: "State the desired change", label: "State the desired change", description: "", item: "Employee Information Update", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true },
		{name: "Reason for change", label: "Reason for change", description: "", item: "Employee Information Update", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true },

		{name: "Job title", label: "Job title", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true, item: "Create a New Job Role"},
		{name: "Employee type", label: "Employee type", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", position: 3, visible_in_portal: 1, required: true, choices: ['Full Time', 'Part Time', 'Intern'] , item: "Create a New Job Role"},
		{name: "Department", label: "Department", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true, item: "Create a New Job Role"},
		{name: "New hire's manager", label: "New hire's manager", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true, item: "Create a New Job Role"},
		{name: "Proposed salary", label: "Proposed salary", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1, required: true, item: "Create a New Job Role"},
		{name: "Proposed bonuses/allowances", label: "Proposed bonuses/allowances", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, item: "Create a New Job Role"},
		{name: "Office Location", label: "Office Location", column_name: "string_ri_07", field_type: "custom_text", col_type: "text", position: 8, visible_in_portal: 1, required: true, item: "Create a New Job Role"},
		{name: "Cost center", label: "Cost center", description: "", item: "Create a New Job Role", column_name: "string_ri_08", field_type: "custom_dropdown", col_type: "dropdown", choices: [["IT"], ["HR"], ["Accounting & Finance"], ["Facilities"], ["Sales"], ["Marketing"], ["Legal"], ["R&D"], ["Supply Chain"]], position: 9, visible_in_portal: 1, required: true},
		{name: "Key roles and responsibilities", label: "Key roles and responsibilities", item: "Create a New Job Role", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 10, visible_in_portal: 1, required: true},
		{name: "Educational qualifications", label: "Educational qualifications", item: "Create a New Job Role", column_name: "text_ri_03", field_type: "custom_paragraph", col_type: "paragraph", position: 11, visible_in_portal: 1, required: true},
		{name: "Work experience requirements", label: "Work experience requirements", item: "Create a New Job Role", column_name: "text_ri_04", field_type: "custom_paragraph", col_type: "paragraph", position: 12, visible_in_portal: 1, required: true},
		{name: "Reason for creating a new job position", label: "Reason for creating a new job position", item: "Create a New Job Role", column_name: "text_ri_05", field_type: "custom_paragraph", col_type: "paragraph", position: 13, visible_in_portal: 1, required: true},
		{name: "Any additional details", label: "Any additional details", item: "Create a New Job Role", column_name: "text_ri_06", field_type: "custom_paragraph", col_type: "paragraph", position: 14, visible_in_portal: 1},

		{name: "Job title", label: "Job title", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true, item: "New Hire Request"},
		{name: "Employee type", label: "Employee type", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", position: 2, visible_in_portal: 1, required: true, choices: ['Full Time', 'Part Time', 'Intern'] , item: "New Hire Request"},
		{name: "Department", label: "Department", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true, item: "New Hire Request"},
		{name: "New hire's manager", label: "New hire's manager", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true, item: "New Hire Request"},
		{name: "New hire's level", label: "New hire's level", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", position: 5, visible_in_portal: 1, required: true, choices: %w(L1 L2 L3) , item: "New Hire Request"},
		{name: "Proposed salary", label: "Proposed salary", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1, required: true, item: "New Hire Request"},
		{name: "Proposed bonuses/allowances", label: "Proposed bonuses/allowances", column_name: "string_ri_07", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, item: "New Hire Request"},
		{name: "Office Location", label: "Office Location", column_name: "string_ri_08", field_type: "custom_text", col_type: "text", position: 8, visible_in_portal: 1, required: true, item: "New Hire Request"},
		{name: "Cost center", label: "Cost center", description: "", item: "New Hire Request", column_name: "string_ri_09", field_type: "custom_dropdown", col_type: "dropdown", choices: [["IT"], ["HR"], ["Accounting & Finance"], ["Facilities"], ["Sales"], ["Marketing"], ["Legal"], ["R&D"], ["Supply Chain"]], position: 9, visible_in_portal: 1, required: true},
		{name: "Key roles and responsibilities", label: "Key roles and responsibilities", item: "New Hire Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 10, visible_in_portal: 1, required: true},
		{name: "Educational qualifications", label: "Educational qualifications", item: "New Hire Request", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 11, visible_in_portal: 1, required: true},
		{name: "Work experience requirements", label: "Work experience requirements", item: "New Hire Request", column_name: "text_ri_03", field_type: "custom_paragraph", col_type: "paragraph", position: 12, visible_in_portal: 1, required: true},
		{name: "Reason for creating a new job position", label: "Reason for creating a new job position", item: "New Hire Request", column_name: "text_ri_04", field_type: "custom_paragraph", col_type: "paragraph", position: 13, visible_in_portal: 1, required: true},
		{name: "Any additional details", label: "Any additional details", item: "New Hire Request", column_name: "text_ri_05", field_type: "custom_paragraph", col_type: "paragraph", position: 14, visible_in_portal: 1},

		{name: "Request for", label: "Request for", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: ['Self', 'Another employee'] , item: "Internal Transfer"},

		{name: "Employee Name", label: "Employee Name", description: "", item: "Remove from Payroll", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
		{name: "Reason", label: "Reason", description: "", item: "Remove from Payroll", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
		{name: "Is there any payment or recovery to be made?", label: "Is there any payment or recovery to be made?", description: "", item: "Remove from Payroll", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: false, placeholder: "Please share the details. For example: PTO, Severance pay, Joining bonus recovery, etc."},
		{name: "Effective date", label: "Effective date", description: "", item: "Remove from Payroll", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}, placeholder: "The employee will not receive wages for the period after this date"},

		{name: "Start date", label: "Start date", description: "", item: "Work from Home", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 1, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "End date", label: "End date", description: "", item: "Work from Home", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "Reason", label: "Reason", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Work from Home"},

		{name: "Issue type", label: "Issue type", description: "", item: "Payroll Issues", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: ['Payslip error', 'Salary not credited', 'Incorrect payment received', 'Tax/Deduction related', 'Other'], position: 1, visible_in_portal: 1, required: true},
		{name: "Select the month(s)", label: "Select the month(s)", description: "", item: "Payroll Issues", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "custom_multi_select_dropdown", choices: %w(January February March April May June July August September October November December), position: 2, visible_in_portal: 1, required: true},
		{name: "Describe the issue", label: "Describe the issue", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Payroll Issues"},

		{name: "Employee name", label: "Employee name", description: "", item: "Employee Termination", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
		{name: "Reason for termination", label: "Reason for termination", description: "", item: "Employee Termination", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
		{name: "Is there any payment or recovery to be made?", label: "Is there any payment or recovery to be made?", description: "", item: "Employee Termination", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: false, placeholder: "Please share the details. For example: PTO, Severance pay, Joining bonus recovery, etc."},
		{name: "Effective date", label: "Effective date", description: "", item: "Employee Termination", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}, placeholder: "The employee will not receive wages for the period after this date"},

		{name: "Employee Name", label: "Employee Name", description: "", item: "Employee Offboarding", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
		{name: "Last date", label: "Last date", description: "", item: "Employee Offboarding", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
		{name: "Reason", label: "Reason", column_name: "string_ri_01", field_type: "custom_paragraph", col_type: "text", position: 3, visible_in_portal: 1, required: true, item: "Employee Offboarding"},

		{name: "Employee name", label: "Employee name", description: "", item: "Employee Status Change", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
		{name: "New employee type", label: "New employee type", description: "", item: "Employee Status Change", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: ['Full time', 'Part time', 'Contractor'], position: 2, visible_in_portal: 1, required: false},
		{name: "New employee status", label: "New employee status", description: "", item: "Employee Status Change", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Exempt Non-exempt), position: 3, visible_in_portal: 1, required: false},
		{name: "New employee rage rate", label: "New employee wage rate", description: "", item: "Employee Status Change", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: false},
		{name: "New job Title", label: "New job title", description: "", item: "Employee Status Change", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: false},
		{name: "Effective date", label: "Effective date", description: "", item: "Employee Status Change", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}, placeholder: "The employee will not receive wages for the period after this date"},
		{name: "Reason for change", label: "Reason for change", column_name: "string_ri_06", field_type: "custom_paragraph", col_type: "text", position: 7, visible_in_portal: 1, required: true, item: "Employee Status Change"},
	]
  end

  def self.finance_catalog_item_fields
		[{name: "Employee Name", label: "Employee Name", description: "", item: "Payroll Setup", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Employee ID", label: "Employee ID", description: "", item: "Payroll Setup", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: false},
			{name: "Employee type", label: "Employee type", description: "", item: "Payroll Setup", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Permanent"], ["Temporary"], ["Intern"]], position: 3, visible_in_portal: 1, required: true},
			{name: "Type of wage", label: "Type of wage", description: "", item: "Payroll Setup", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Hourly"], ["Daily"], ["Monthly"]], position: 4, visible_in_portal: 1, required: true},
			{name: "Wage Rate/Salary", label: "Wage Rate/Salary", description: "", item: "Payroll Setup", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true},
			{name: "Set up direct deposit", label: "Set up direct deposit", description: "", item: "Payroll Setup", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Yes"], ["No"]], position: 6, visible_in_portal: 1, required: true},
			{name: "Issue type", label: "Issue type", description: "", item: "Payroll Issues", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: ['Payslip error', 'Salary not credited', 'Incorrect payment received', 'Tax/Deduction related', 'Other'], position: 1, visible_in_portal: 1, required: true},
			{name: "Select the month(s)", label: "Select the month(s)", description: "", item: "Payroll Issues", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", choices: %w(January February March April May June July August September October November December), position: 2, visible_in_portal: 1, required: true},
			{name: "Describe the issue", label: "Describe the issue", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Payroll Issues"},
			{name: "Employee Name", label: "Employee Name", description: "", item: "Remove from Payroll", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Employee ID", label: "Employee ID", description: "", item: "Remove from Payroll", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1},
       		{name: "Reason", label: "Reason", description: "", item: "Remove from Payroll", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},
      		{name: "Is there any payment or recovery to be made?", label: "Is there any payment or recovery to be made?", description: "", item: "Remove from Payroll", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1},
		 {name: "Effective date", label: "Effective date", description: "", item: "Remove from Payroll", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 5, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Reason", label: "Reason", description: "", item: "Advance Payroll Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 1, visible_in_portal: 1, required: true},
			{name: "Amount required", label: "Amount required", description: "", item: "Advance Payroll Request", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 2, visible_in_portal: 1, required: true},
			{name: "By when do you require it?", label: "By when do you require it?", description: "", item: "Advance Payroll Request", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "How would you like to repay the advance?", label: "How would you like to repay the advance?", description: "", item: "Advance Payroll Request", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [['Lump-sum deduction from the next paycheck'], ['Equal deductions from the upcoming paychecks']], position: 4, visible_in_portal: 1, required: true},
			{name: "I authorize the company to deduct any unpaid advances from the salary owed to me if I terminate my employment before complete repayment", label: "I authorize the company to deduct any unpaid advances from the salary owed to me if I terminate my employment before complete repayment", description: "", item: "Advance Payroll Request", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 5, visible_in_portal: 1},
			{name: "I authorize the payroll team to deduct any tax applicable for the advance amount", label: "I authorize the payroll team to deduct any tax applicable for the advance amount", description: "", item: "Advance Payroll Request", column_name: "boolean_ri_02", field_type: "custom_checkbox", col_type: "checkbox", position: 6, visible_in_portal: 1},

			{name: "What do you want to do?", label: "What do you want to do?", description: "", item: "Direct Deposit", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: [['Set up direct deposit'], ['Update bank details']]},
			{name: "Account holder's name", label: "Account holder's name", description: "", item: "Direct Deposit", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Bank name", label: "Bank name", description: "", item: "Direct Deposit", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Account number", label: "Account number", description: "", item: "Direct Deposit", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "IBAN/Routing number", label: "IBAN/Routing number", description: "", item: "Direct Deposit", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true},
			{name: "Customer name/ID", label: "Customer name/ID", description: "", item: "Customer Refund", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Customer email", label: "Customer email", description: "", item: "Customer Refund", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Invoice number/Order details", label: "Invoice number/Order details", description: "", item: "Customer Refund", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1},
			{name: "Requested amount", label: "Requested amount", description: "", item: "Customer Refund", column_name: "integer_ri_01", field_type: "custom_number", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Reason for refund", label: "Reason for refund", description: "", item: "Customer Refund", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1, required: true},
			{name: "Purpose", label: "Purpose", description: "", item: "Corporate Credit Card", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 1, visible_in_portal: 1, required: true},
			{name: "Expected expenditure", label: "Expected expenditure", description: "", item: "Corporate Credit Card", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Anticipated credit card return date", label: "Anticipated credit card return date", description: "", item: "Corporate Credit Card", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "I have read the company's policy on charges that can be placed on the corporate credit card", label: "I have read the company's policy on charges that can be placed on the corporate credit card", description: "", item: "Corporate Credit Card", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 4, visible_in_portal: 1, required: true},
			{name: "I understand that any personal expenses made by me via the corporate card will be recovered from my salary.", label: "I understand that any personal expenses made by me via the corporate card will be recovered from my salary.", description: "", item: "Corporate Credit Card", column_name: "boolean_ri_02", field_type: "custom_checkbox", col_type: "checkbox", position: 5, visible_in_portal: 1, required: false},
			{name: "Customer name/ID", label: "Customer name/ID", description: "", item: "Invoice Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Customer email", label: "Customer email", description: "", item: "Invoice Request", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "PO number", label: "PO number", description: "", item: "Invoice Request", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Provide details of the goods/services provided with their dates and costs", label: "Provide details of the goods/services provided with their dates and costs", description: "", item: "Invoice Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1, required: true},
			{name: "Total amount", label: "Total amount", description: "", item: "Invoice Request", column_name: "integer_ri_02", field_type: "custom_number", col_type: "number", position: 5, visible_in_portal: 1, required: true},
			{name: "Billing address", label: "Billing address", description: "", item: "Invoice Request", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 6, visible_in_portal: 1, required: true},
			{name: "Shipping address", label: "Shipping address", description: "", item: "Invoice Request", column_name: "text_ri_03", field_type: "custom_paragraph", col_type: "paragraph", position: 7, visible_in_portal: 1, required: true},
			{name: "Amount required", label: "Amount required", description: "", item: "Advance Cash Request", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Purpose", label: "Purpose", description: "", item: "Advance Cash Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
			{name: "Date needed by", label: "Date needed by", description: "", item: "Advance Cash Request", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "I have read and agree to comply with our cash advance policy", label: "I have read and agree to comply with our cash advance policy", description: "", item: "Advance Cash Request", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 4, visible_in_portal: 1},
			{name: "Vendor name", label: "Vendor name", description: "", item: "Vendor Payment Problem", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Vendor email/ID", label: "Vendor email/ID", description: "", item: "Vendor Payment Problem", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: false},
			{name: "Invoice number/Order details", label: "Invoice number/Order details", description: "", item: "Vendor Payment Problem", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: false},
			{name: "What is the issue?", label: "What is the issue?", description: "", item: "Vendor Payment Problem", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", position: 4, visible_in_portal: 1, required: true, choices: ["Vendor hasn't received the payment", "Vendor has received the wrong payment", 'Other']},
			{name: "Any additional details", label: "Any additional details", description: "", item: "Vendor Payment Problem", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1, required: true},
			{name: "What is your inquiry related to?", label: "What is your inquiry related to?", description: "", item: "Tax-related Inquiry", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: ['Monthly tax deduction', 'Annual statement deduction', 'Others']},
			{name: "Details", label: "Details", description: "", item: "Tax-related Inquiry", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
			{name: "Expense details", label: "Expense details", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true, item: "Expense Claims"},
			{name: "Claim amount", label: "Claim amount", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 2, visible_in_portal: 1, required: true, item: "Expense Claims"},
			{name: "I have attached the bills and receipts for the expenses I am claiming", label: "I have attached the bills and receipts for the expenses I am claiming", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 3, visible_in_portal: 1, required: false, item: "Expense Claims"},
			{name: "Select finance application", label: "Select finance application", description: "", item: "Finance Application Access", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: %w[Coupa Netsuite ADP SAP]},
			{name: "Type of access", label: "Type of access", description: "", item: "Finance Application Access", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 2, visible_in_portal: 1, required: true, choices: %w[Viewer Manager Administrator]},
			{name: "Select finance application", label: "Select finance application", description: "", item: "Finance Application Support", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, visible_in_portal: 1, required: true, choices: %w[Coupa Netsuite ADP SAP]},
      		{name: "What do you need support with?", label: "What do you need support with?", description: "", item: "Finance Application Support", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
			{name: "Customer name", label: "Customer name", description: "", item: "Credit Note Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Customer email/ID", label: "Customer email/ID", description: "", item: "Credit Note Request", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Invoice number/Order details", label: "Invoice number/Order details", description: "", item: "Credit Note Request", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1},
			{name: "Reason for refunding credits", label: "Reason for refunding credits", description: "", item: "Credit Note Request", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", position: 4, visible_in_portal: 1, required: true, choices: ['Wrong amount charged', 'Excess payment', 'Order cancellation', 'Product issues']},
		 {name: "Amount to be credited", label: "Amount to be credited", description: "", item: "Credit Note Request", column_name: "integer_ri_02", field_type: "custom_number", col_type: "number", position: 5, visible_in_portal: 1, required: true},
			{name: "Do you have the customer's confirmation attached", label: "Do you have the customer's confirmation attached ?", description: "", item: "Credit Note Request", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", position: 6, visible_in_portal: 1, required: true, choices: %w(Yes No)},
			{name: "Vendor's name", label: "Vendor's name", description: "", item: "Change Vendor Details", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Vendor's registered email", label: "Vendor's registered email", description: "", item: "Change Vendor Details", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},			{name: "Purpose", label: "Purpose", description: "", item: "Finance Application Access", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},
			{name: "Details", label: "Details", description: "", item: "Change Vendor Details", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},
			{name: "Customer email/ID", label: "Customer email/ID", description: "", item: "Invoice Problems", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Invoice number/Order details", label: "Invoice number/Order details", description: "", item: "Invoice Problems", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: false},
			{name: "State the issue", label: "State the issue", description: "", item: "Invoice Problems", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Vendor's name (as per bank)", label: "Vendor's name (as per bank)", description: "", item: "Vendor Registration", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Vendor's address", label: "Vendor's address", item: "Vendor Registration", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true, placeholder: "Please include the city, zipcode, state and country details in the address"},
			{name: "Vendor primary contact name", label: "Vendor primary contact name", description: "", item: "Vendor Registration", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Vendor email", label: "Vendor email", description: "", item: "Vendor Registration", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Vendor tax-id", label: "Vendor tax-id", description: "", item: "Vendor Registration", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true},
			{name: "I have attached a copy of voided check or a bank letter/statement specifying the account information", label: "I have attached a copy of voided check or a bank letter/statement specifying the account information", description: "", item: "Vendor Registration", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 6, visible_in_portal: 1},
		    {name: "University/College/Institution name", label: "University/College/Institution name", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true, item: "Tuition Reimbursement"},
			{name: "Program name", label: "Program name", column_name: "string_ri_01", field_type: "custom_text", col_type: "custom_text", position: 2, visible_in_portal: 1, required: true, item: "Tuition Reimbursement"},
			{name: "Tuition fees", label: "Tuition fees", column_name: "string_ri_02", field_type: "custom_text", col_type: "custom_text", position: 3, visible_in_portal: 1, required: true, item: "Tuition Reimbursement"},
			{name: "Reason for taking this course", label: "Reason for taking this course", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1, required: true, item: "Tuition Reimbursement", placeholder: "How will taking this course improve your skills?"},
			{name: "Credit hours", label: "Credit hours", column_name: "string_ri_03", field_type: "custom_text", col_type: "custom_text", position: 5, visible_in_portal: 1, required: false, item: "Tuition Reimbursement"},
			{name: "Course start date", label: "Course start date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: false, item: "Tuition Reimbursement", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Course end date", label: "Course end date", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 7, visible_in_portal: 1, required: false, item: "Tuition Reimbursement", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "I have attached the fee receipts for this course", label: "I have attached the fee receipts for this course", description: "", item: "Tuition Reimbursement", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 8, visible_in_portal: 1},
			{name: "Vendor name", label: "Vendor name", description: "", item: "Vendor Payment Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Vendor email/ID", label: "Vendor email/ID", description: "", item: "Vendor Payment Request", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: false},
			{name: "PO number", label: "PO number", description: "", item: "Vendor Payment Request", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: false},
			{name: "I have attached the invoice", label: "I have attached the invoice", description: "", item: "Vendor Payment Request", column_name: "text_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 5, visible_in_portal: 1},
			{name: "Payment amount", label: "Payment amount", description: "", item: "Vendor Payment Request", column_name: "integer_ri_02", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Category", label: "Category", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 1, visible_in_portal: 1, required: true, item: "Benefits Reimbursement", choices: ['Gym', 'Books', 'Telephone Bills', 'Online Courses']},
			{name: "Amount spent", label: "Amount spent", description: "", item: "Benefits Reimbursement", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 2, visible_in_portal: 1, required: true},
			{name: "Purchase date", label: "Purchase date", description: "", item: "Benefits Reimbursement", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "I have attached a proof of purchase for the items I am claiming reimbursement for", label: "I have attached a proof of purchase for the items I am claiming reimbursement for", description: "", item: "Benefits Reimbursement", column_name: "boolean_ri_02", field_type: "custom_checkbox", col_type: "checkbox", position: 4, visible_in_portal: 1},
			{name: "My registered name is present on the invoice", label: "My registered name is present on the invoice", description: "", item: "Benefits Reimbursement", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 5, visible_in_portal: 1},

			{name: "Bank Name", label: "Bank Name", description: "", item: "Employment and Salary Details for a Named Bank", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: false},
			{name: "Bank Address line 1", label: "Bank Address line 1", description: "", item: "Employment and Salary Details for a Named Bank", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: false},
			{name: "Bank Address line 2", label: "Bank Address line 2", description: "", item: "Employment and Salary Details for a Named Bank", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: false},
			{name: "Bank Address line 3", label: "Bank Address line 3", description: "", item: "Employment and Salary Details for a Named Bank", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: false},
			{name: "Bank Address line 4", label: "Bank Address line 4", description: "", item: "Employment and Salary Details for a Named Bank", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: false},
			{name: "Additional Comments", label: "Additional Comments", item: "Employment and Salary Details for a Named Bank", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 6, visible_in_portal: 1, required: false},
		]

  end

  def self.facilities_catalog_item_fields
		[

			{name: "Event name", label: "Event name", description: "", item: "Audio/Video", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Event type", label: "Event type", description: "", item: "Audio/Video", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", position: 2, visible_in_portal: 1, required: true, choices: ['Conference', 'Internal event', 'Meeting Office', 'Party']},
			{name: "Event location - room name/number", label: "Event location - room name/number", description: "", item: "Audio/Video", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Event date and start time", label: "Event date and start time", description: "", item: "Audio/Video", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true},
			{name: "Event duration (in hrs)", label: "Event duration (in hrs)", item: "Audio/Video", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1},
			{name: "Microphone requirements", label: "Microphone requirements", description: "", item: "Audio/Video", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", position: 6, visible_in_portal: 1, required: true, choices: ["Hand-held wired mic", "Wireless hand-held mic", "Podium mic", "Lapel mic"]},
			{name: "Number of microphones of each type", label: "Number of microphones of each type", description: "", item: "Audio/Video", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true, placeholder: 'You can separate the numbers with a comma if you\'ve chosen more than one type of microphone'},
			{name: "Preferred audio/video recording format", label: "Preferred audio/video recording format", description: "", item: "Audio/Video", column_name: "string_ri_07", field_type: "custom_dropdown", col_type: "dropdown", position: 8, visible_in_portal: 1, required: true, choices: %w(mp4 mov avi mp3)},
			{name: "Any additional details", label: "Any additional details", item: "Audio/Video", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 9, visible_in_portal: 1},

			{name: "Current location", label: "Current location", description: "", item: "Cubicle/Desk Move", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Destination location", label: "Destination location", description: "", item: "Cubicle/Desk Move", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Additional items to be moved", label: "Additional items to be moved", description: "", item: "Cubicle/Desk Move", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", position: 3, choices: %w(Desk Computer Printer), visible_in_portal: 1, required: true},
			{name: "Desired move date", label: "Desired move date", description: "", item: "Cubicle/Desk Move", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Purpose", label: "Purpose", item: "Cubicle/Desk Move", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1, required: true},

			{name: "What is the reason for requesting this?", label: "What is the reason for requesting this?", item: "Security Camera Footage Access", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 1, visible_in_portal: 1, required: true},
			{name: "Where is the security camera located?", label: "Where is the security camera located?", item: "Security Camera Footage Access", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Around what time did the incident occur?", label: "Around what time did the incident occur?", item: "Security Camera Footage Access", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true},
			{name: "I declare that I will adhere to our security policy and not record the footage on a private device", label: "I declare that I will adhere to our security policy and not record the footage on a private device", item: "Security Camera Footage Access", column_name: "boolean_ri_01", field_type: "custom_checkbox", col_type: "checkbox", position: 4, visible_in_portal: 1},

			{name: "Swag type", label: "Swag type", description: "", item: "Employee Swag", column_name: "string_ri_01", field_type: "custom_multi_select_dropdown", col_type: "dropdown", position: 1, choices: %w(Tshirt Jacket Bag Cup Pen Cap), visible_in_portal: 1, required: true},
			{name: "Number of items", label: "Number of items", description: "", item: "Employee Swag", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true, placeholder: 'You can separate the numbers with a comma if you\'ve chosen more than one'},
			{name: "Approximate Budget", label: "Approximate Budget", description: "", item: "Employee Swag", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Cost centre", label: "Cost centre", description: "", item: "Employee Swag", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", position: 4, choices: [["IT"], ["HR"], ["Accounting & Finance"], ["Facilities"], ["Sales"], ["Marketing"], ["Legal"], ["R&D"], ["Supply Chain"]], visible_in_portal: 1, required: true},
			{name: "Swag design link and details", label: "Swag design link and details", item: "Employee Swag", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1, required: true},
			{name: "By when is it required", label: "By when is it required", description: "", item: "Employee Swag", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},

			{name: "Location", label: "Location", description: "", item: "Employee Travel", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Purpose", label: "Purpose", description: "", item: "Employee Travel", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", position: 2, choices: [["Event"], ["Business Meeting"]], visible_in_portal: 1, required: true},
			{name: "From", label: "From", description: "", item: "Employee Travel", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "To", label: "To", description: "", item: "Employee Travel", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},

			{name: "From Location", label: "From (Location)", description: "", item: "Book Flight Tickets", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "To Location", label: "To (Location)", description: "", item: "Book Flight Tickets", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Onward journey date", label: "Onward journey date", description: "", item: "Book Flight Tickets", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Return journey date", label: "Return journey date", description: "", item: "Book Flight Tickets", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Purpose", label: "Purpose", description: "", item: "Book Flight Tickets", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", position: 5, choices: [["Event"], ["Business Meeting"]], visible_in_portal: 1, required: true},
			{name: "Preferred timings", label: "Preferred timings", description: "", item: "Book Flight Tickets", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1},

			{name: "Location in the office", label: "Location in the office", description: "", item: "Workstation Setup", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Requirements", label: "Requirements", description: "", item: "Workstation Setup", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 1, choices: [["Monitor"], ["Phone"]], visible_in_portal: 1, required: true},
			{name: "Any additional details ", label: "Any additional details ", description: "", item: "Workstation Setup", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1},

			{name: "Location", label: "Location", description: "", item: "Car Rental", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "From", label: "From", description: "", item: "Car Rental", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true},
			{name: "To", label: "To", description: "", item: "Car Rental", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true},
			{name: "Purpose of rent", label: "Purpose of rent", item: "Car Rental", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 7, visible_in_portal: 1, required: true},
			{name: "Any additional details", label: "Any additional details", item: "Car Rental", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 8, visible_in_portal: 1},
			{name: "Vehicle Type", label: "Vehicle Type", description: "", item: "Parking Permit", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", position: 1, choices: [["Bike"], ["Car"]], visible_in_portal: 1, required: true},
			{name: "Licence Number", label: "Licence Number", description: "", item: "Parking Permit", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Supplies required", label: "Supplies required", item: "Office Supplies", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},
			{name: "Room Name", label: "Room Number", description: "", item: "Book a Meeting Room", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "From", label: "From", description: "", item: "Book a Meeting Room", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1, required: true},
			{name: "To", label: "To", description: "", item: "Book a Meeting Room", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true},
			{name: "Reason", label: "Reason", item: "Book a Meeting Room", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1},
			{name: "Which item are you facing an issue with?", label: "Which item are you facing an issue with?", description: "", item: "Furniture and Equipment Issues", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "What is wrong with the item?", label: "What is wrong with the item?", description: "", item: "Furniture and Equipment Issues", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},

			{name: "What is the problem?", label: "What is the problem?", description: "", item: "Food & Beverage Issues", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 1, choices: [["Out of stock items"], ["Quality-related"], ["Menu-related"], ["Hygiene-related"], ["Equipment not working"], ["Others"]], visible_in_portal: 1, required: true},
			{name: "Where are you facing this?", label: "Where are you facing this?", description: "", item: "Food & Beverage Issues", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [["In the breakroom"], ["In the cafeteria"], ["With a vending machine"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Describe your concern", label: "Describe your concern", description: "", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Food & Beverage Issues"},

			{name: "Issue type", label: "Issue type", description: "", item: "Plumbing, Fire Safety and Electrical Issues", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Plumbing problem"], ["Fire supression system problem"], ["Electrical problem"]], position: 1, visible_in_portal: 1, required: true},
			{name: "Location where it is being faced", label: "Location where it is being faced", description: "", item: "Plumbing, Fire Safety and Electrical Issues", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Additional details", label: "Additional details", item: "Plumbing, Fire Safety and Electrical Issues", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1},

			{name: "What is the problem", label: "What is the problem", description: "", item: "Elevator Issues", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 1, choices: [["Lift not functioning"], ["Lights not working"], ["Fan not working"], ["Buttons not working"], ["Defective door"], ["Excessive speed"], ["Elevator doesn't stop at the floor's level"], ["Elevator getting stuck between floors"], ["Other"]], visible_in_portal: 1, required: true},
			{name: "Elevator location", label: "Elevator location", description: "", item: "Elevator Issues", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Additional details", label: "Additional details", item: "Elevator Issues", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1},

			{name: "What is the problem?", label: "What is the problem?", description: "", item: "Grounds Maintenance Issues", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Pruning-related"], ["Mowing-related"], ["Snow removal-related"], ["Cleanliness related"], ["Other"]], position: 1, visible_in_portal: 1, required: true},
			{name: "Describe the problem", label: "Describe the problem", item: "Grounds Maintenance Issues", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
			{name: "Location where it is being faced", label: "Location where it is being faced", description: "", item: "Grounds Maintenance Issues", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},

			{name: "Location where it's required", label: "Location where it's required", description: "", item: "Cleaning Services", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true, placeholder: 'Mention the building area, floor details and the room/workstation name or number' },
			{name: "Why is it required?", label: "Why is it required?", description: "", item: "Cleaning Services", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["There's a food/beverage spill"], ["There's an insect infestation"], ["The area needs to be sanitized"], ["General uncleanliness in the area"], ["Other"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Additional details about the services required", label: "Additional details about the services required", item: "Cleaning Services", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},

			{name: "Pests to be controlled", label: "Pests to be controlled", description: "", item: "Pest Control", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 1, choices: [["Ants"], ["Termites"], ["Cockroaches"], ["Mosquitos"], ["Rodents"], ["Bed Bugs"], ["Fleas/Flies"]], visible_in_portal: 1, required: true},
			{name: "Severity of the problem", label: "Severity of the problem", description: "", item: "Pest Control", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Low"], ["Medium"], ["High"], ["Very High"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Location", label: "Location", description: "", item: "Pest Control", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true, placeholder: 'Mention the building area, floor details and the room/workstation name or number'},

			{name: "Which item requires maintenance?", label: "Which item requires maintenance?", description: "", item: "General Maintenance Requests", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "What is wrong with the item?", label: "What is wrong with the item?", item: "General Maintenance Requests", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
			{name: "Since when is it malfunctioning?", label: "Since when is it malfunctioning?", description: "", item: "General Maintenance Requests", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},

			{name: "Days on which access is required:", label: "Days on which access is required:", description: "", item: "Weekend Office Access", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Saturday"], ["Sunday"]], position: 1, visible_in_portal: 1, required: true},
			{name: "Access start date and time", label: "Access start date and time", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1, required: true, item: "Weekend Office Access"},
			{name: "For how many hours will you be in the office?", label: "For how many hours will you be in the office?", description: "", item: "Weekend Office Access", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Which areas do you need access to?", label: "Which areas do you need access to?", description: "", item: "Weekend Office Access", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true, placeholder: 'Mention the floors and rooms that you need access to' },
			{name: "Why do you need to use the office during the weekend?", label: "Why do you need to use the office during the weekend?", item: "Weekend Office Access", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1, required: true},

			{name: "Full name", label: "Full name", description: "", item: "Visitor Access Card", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Visitor address", label: "Visitor address", item: "Visitor Access Card", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},
			{name: "Visitor mobile number", label: "Visitor mobile number", description: "", item: "Visitor Access Card", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Check in date and time", label: "Check in date and time", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 5, visible_in_portal: 1, required: true, item: "Visitor Access Card"},
			{name: "Check out date and time", label: "Check out date and time", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: true, item: "Visitor Access Card"},
			{name: "Purpose of visit", label: "Purpose of visit", item: "Visitor Access Card", column_name: "text_ri_03", field_type: "custom_paragraph", col_type: "paragraph", position: 7, visible_in_portal: 1, required: true},

			{name: "First name", label: "First name", description: "", item: "Business Cards", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Last name", label: "Last name", description: "", item: "Business Cards", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Job title", label: "Job title", description: "", item: "Business Cards", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Phone number", label: "Phone number", description: "", item: "Business Cards", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true},
			{name: "Email address", label: "Email address", description: "", item: "Business Cards", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1, required: true},
			{name: "Cost center", label: "Cost center", description: "", item: "Business Cards", column_name: "string_ri_06", field_type: "custom_dropdown", col_type: "dropdown", choices: [["IT"], ["HR"], ["Accounting & Finance"], ["Facilities"], ["Sales"], ["Marketing"], ["Legal"], ["R&D"], ["Operations"], ["Engineering"], ["Customer Service"], ["Product Management"]], position: 7, visible_in_portal: 1},
			{name: "Number of cards required", label: "Number of cards required", description: "", item: "Business Cards", column_name: "string_ri_07", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(50 100 150 200 300 500), position: 8, visible_in_portal: 1, required: true},
			{name: "Date by when it's required", label: "Date by when it's required", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 9, visible_in_portal: 1, required: true, item: "Business Cards", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},

			{name: "Furniture details", label: "Furniture details", description: "", item: "Office Furniture Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "The furniture(s) will:", label: "The furniture(s) will:", description: "", item: "Office Furniture Request", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Replace an existing furniture"], ["Be an additional furniture"], ["Both (in the case of multiple furnitures)"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Why is it required?", label: "Why is it required?", item: "Office Furniture Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},
			{name: "Where is this required?", label: "Where is this required?", description: "", item: "Office Furniture Request", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true, placeholder: 'Mention the building area, floor details and the room/workstation name or number'},

			{name: "Equipment name", label: "Equipment name", description: "", item: "Equipment Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "This equipment will:", label: "This equipment will:", description: "", item: "Equipment Request", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Replace an existing equipment"], ["Be an additional equipment"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Why is it required?", label: "Why is it required?", item: "Equipment Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, placeholder: 'Mention the building area, floor details and the room/workstation name or number'},
			{name: "Where is this required?", label: "Where is this required?", description: "", item: "Equipment Request", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Type", label: "Type", description: "", item: "Equipment Request", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Permanent"], ["Rental"]], position: 5, visible_in_portal: 1, required: true},

			{name: "Event name", label: "Event name", description: "", item: "Catering", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Event type", label: "Event type", description: "", item: "Catering", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Conference"], ["Internal event"], ["Meeting"], ["Office Party"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Event location - Room name/number", label: "Event location - Room name/number", description: "", item: "Catering", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Cost center", label: "Cost center", description: "", item: "Catering", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["IT"], ["HR"], ["Accounting & Finance"], ["Facilities"], ["Sales"], ["Marketing"], ["Legal"], ["R&D"], ["Supply Chain"]], position: 4, visible_in_portal: 1, required: true},
			{name: "Event date and start time", label: "Event date and start time", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 5, visible_in_portal: 1, required: true, item: "Catering"},
			{name: "Event duration (in hrs)", label: "Event duration (in hrs)", description: "", item: "Catering", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1, required: true},
			{name: "Expected number of attendees", label: "Expected number of attendees", description: "", item: "Catering", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},
			{name: "Meal preference", label: "Meal preference", description: "", item: "Catering", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 8, choices: [["Veg"], ["Non Veg"], ["Vegan"]], visible_in_portal: 1, required: true},
			{name: "Meal type", label: "Meal type", description: "", item: "Catering", column_name: "msf_02", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", position: 9, choices: [["Morning Tea/Coffee"], ["Breakfast"], ["Afternoon Tea/Coffee"], ["Lunch"], ["Dinner"], ["Buffet"], ["Snacks"]], visible_in_portal: 1, required: true},
			{name: "Preferred meal timings", label: "Preferred meal timings", description: "", item: "Catering", column_name: "string_ri_07", field_type: "custom_text", col_type: "text", position: 10, visible_in_portal: 1, required: true},
			{name: "Meal details", label: "Meal details", item: "Catering", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 11, visible_in_portal: 1, placeholder: 'Please include any information on dietary restrictions, etc'},
			{name: "Any additional details", label: "Any additional details", item: "Catering", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 12, visible_in_portal: 1},

			{name: "Event name", label: "Event name", description: "", item: "Event Setup", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Event type", label: "Event type", description: "", item: "Event Setup", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Conference"], ["Internal event"], ["Meeting"], ["Office Party"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Event location - Room name/number", label: "Event location - Room name/number", description: "", item: "Event Setup", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Event details", label: "Event details", item: "Event Setup", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1, required: true},
			{name: "Cost center", label: "Cost center", description: "", item: "Event Setup", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["IT"], ["HR"], ["Accounting & Finance"], ["Facilities"], ["Sales"], ["Marketing"], ["Legal"], ["R&D"], ["Supply Chain"]], position: 5, visible_in_portal: 1, required: true},
			{name: "Event date and start time", label: "Event date and start time", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: true, item: "Event Setup"},
			{name: "Event duration (in hrs)", label: "Event duration (in hrs)", description: "", item: "Event Setup", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},
			{name: "Expected number of attendees", label: "Expected number of attendees", description: "", item: "Event Setup", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 8, visible_in_portal: 1, required: true},
			{name: "requirements", label: "Setup requirements", item: "Event Setup", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 9, visible_in_portal: 1, required: true},
			{name: "Location", label: "Location", description: "", item: "Book Accommodation", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Purpose", label: "Purpose", description: "", item: "Book Accommodation", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Conference"], ["Internal event"], ["Meeting"], ["Office Party"]], position: 2, visible_in_portal: 1},
			{name: "From", label: "From", description: "", item: "Book Accommodation", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "To", label: "To", description: "", item: "Book Accommodation", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 4, visible_in_portal: 1, required: true, field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Additional Details", label: "Additional Details", item: "Book Accommodation", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1}
		]
  end

  def self.legal_catalog_item_fields
    [
			{name: "Name of the counter-party", label: "Name of the counter-party", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Purpose of the NDA", label: "Purpose of the NDA", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Whose template are we using?", label: "Whose template are we using?", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Standard (our template)"], ["Shared by the counter-party"]], position: 3, visible_in_portal: 1, required: true},
			{name: "Is any PII shared?", label: "Is any PII shared?", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 4, visible_in_portal: 1, required: true},
			{name: "Prospective deal value", label: "Prospective deal value", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 5, visible_in_portal: 1},
			{name: "Is it a mutual NDA?", label: "Is it a mutual NDA?", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Yes"], ["One-sided (third party has shared information)"], ["One-sided (we have shared information)"]], position: 6, visible_in_portal: 1, required: true},
			{name: "Counter-party's country", label: "Counter-party's country", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},
			{name: "Which of our affiliated companies is signing the NDA?", label: "Which of our affiliated companies is signing the NDA?", description: "", item: "Non-Disclosure Agreement Review (Customer)", column_name: "string_ri_07", field_type: "custom_text", col_type: "text", position: 8, visible_in_portal: 1, required: true},

			{name: "Name of the prospect", label: "Name of the prospect", description: "", item: "Proof of Concept Agreement Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Project/Purpose of the POC", label: "Project/Purpose of the POC", item: "Proof of Concept Agreement Review (Customer)", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},
			{name: "Prospective deal value", label: "Prospective deal value", description: "", item: "Proof of Concept Agreement Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 3, visible_in_portal: 1, required: true},
			{name: "Prospect's country", label: "Prospect's country", description: "", item: "Proof of Concept Agreement Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Start date", label: "Start date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 5, visible_in_portal: 1, required: true, item: "Proof of Concept Agreement Review (Customer)", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "End date", label: "End date", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: true, item: "Proof of Concept Agreement Review (Customer)", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Which of our affiliated companies is signing the POC?", label: "Which of our affiliated companies is signing the POC?", description: "", item: "Proof of Concept Agreement Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "Master Services Agreement Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s)", label: "Product(s)", description: "", item: "Master Services Agreement Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "Master Services Agreement Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 3, visible_in_portal: 1, required: true},
			{name: "Customer's region", label: "Customer's region", description: "", item: "Master Services Agreement Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Whose template are we using?", label: "Whose template are we using?", description: "", item: "Master Services Agreement Review (Customer)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Standard (our template)"], ["Shared by the counter-party"]], position: 5, visible_in_portal: 1, required: true},
			{name: "Is it an existing customer?", label: "Is it an existing customer?", description: "", item: "Master Services Agreement Review (Customer)", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 6, visible_in_portal: 1, required: true},
			{name: "Does this have the approval of your department head?", label: "Does this have the approval of your department head?", description: "", item: "Master Services Agreement Review (Customer)", column_name: "string_ri_06", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 7, visible_in_portal: 1, required: true},
			{name: "Which of our affiliated companies is signing the MSA?", label: "Which of our affiliated companies is signing the MSA?", description: "", item: "Master Services Agreement Review (Customer)", column_name: "string_ri_07", field_type: "custom_text", col_type: "text", position: 8, visible_in_portal: 1, required: true},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "Amendment/Addendum (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Addendum/Amendment to which agreement?", label: "Addendum/Amendment to which agreement?", description: "", item: "Amendment/Addendum (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Details of changes required", label: "Details of changes required", description: "", item: "Amendment/Addendum (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Customer's region", label: "Customer's region", description: "", item: "Amendment/Addendum (Customer)", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Does this have the approval of your department head?", label: "Does this have the approval of your department head?", description: "", item: "Amendment/Addendum (Customer)", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 5, visible_in_portal: 1, required: true},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "Service Order Form/Change Order Form Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s)", label: "Product(s)", description: "", item: "Service Order Form/Change Order Form Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Customer's region", label: "Customer's region", description: "", item: "Service Order Form/Change Order Form Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "Service Order Form/Change Order Form Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Purpose", label: "Purpose", item: "Service Order Form/Change Order Form Review (Customer)", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1, required: true},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "Statement of Work Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Service(s)", label: "Service(s)", description: "", item: "Statement of Work Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Customer's region", label: "Customer's region", description: "", item: "Statement of Work Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "Statement of Work Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Purpose", label: "Purpose", item: "Statement of Work Review (Customer)", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 5, visible_in_portal: 1, required: true},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "Online Terms Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s)", label: "Product(s)", description: "", item: "Online Terms Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Region", label: "Region", description: "", item: "Online Terms Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "Online Terms Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Which terms have they proposed a change to?", label: "Which terms have they proposed a change to?", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", choices: [["Ex: Terms of Service"], ["Privacy Policy"], ["Supplemental Terms"], ["Data Processing Addendum"], ["Professional Services Agreement"]], position: 5, visible_in_portal: 1, required: true, item: "Online Terms Review (Customer)"},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "Purchase Order T&Cs - Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s)", label: "Product(s)", description: "", item: "Purchase Order T&Cs - Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Region", label: "Region", description: "", item: "Purchase Order T&Cs - Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "Purchase Order T&Cs - Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Is it an existing customer?", label: "Is it an existing customer?", description: "", item: "Purchase Order T&Cs - Review (Customer)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 5, visible_in_portal: 1, required: true},
			{name: "Does this have the approval of your department head?", label: "Does this have the approval of your department head?", description: "", item: "Purchase Order T&Cs - Review (Customer)", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 6, visible_in_portal: 1, required: true},
			{name: "Which of our affiliated companies is signing the PO?", label: "Which of our affiliated companies is signing the PO?", description: "", item: "Purchase Order T&Cs - Review (Customer)", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "Data Protection Addendum Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s)", label: "Product(s)", description: "", item: "Data Protection Addendum Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Region", label: "Region", description: "", item: "Data Protection Addendum Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "Data Protection Addendum Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Whose template are we using?", label: "Whose template are we using?", description: "", item: "Data Protection Addendum Review (Customer)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Standard (our template)"], ["Shared by the counter-party"]], position: 5, visible_in_portal: 1, required: true},
			{name: "What PII is involved?", label: "What PII is involved?", description: "", item: "Data Protection Addendum Review (Customer)", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1, required: true},
			{name: "Location of the data centre", label: "Location of the data centre", description: "", item: "Data Protection Addendum Review (Customer)", column_name: "string_ri_06", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(EU NA), position: 7, visible_in_portal: 1, required: true},

			{name: "Name of the customer", label: "Name of the customer", description: "", item: "End User License Agreement Review (Customer)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s)", label: "Product(s)", description: "", item: "End User License Agreement Review (Customer)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Region", label: "Region", description: "", item: "End User License Agreement Review (Customer)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "End User License Agreement Review (Customer)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},

			{name: "Name of the prospective vendor", label: "Name of the prospective vendor", description: "", item: "Non-Disclosure Agreement Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Purpose of the NDA", label: "Purpose of the NDA", description: "", item: "Non-Disclosure Agreement Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Whose template are we using?", label: "Whose template are we using?", description: "", item: "Non-Disclosure Agreement Review (Vendor)", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Standard (our template)"], ["Shared by the counter-party"]], position: 3, visible_in_portal: 1, required: true},
			{name: "Is any PII shared?", label: "Is any PII shared?", description: "", item: "Non-Disclosure Agreement Review (Vendor)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 4, visible_in_portal: 1, required: true},
			{name: "Is it a mutual NDA?", label: "Is it a mutual NDA?", description: "", item: "Non-Disclosure Agreement Review (Vendor)", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Yes"], ["One-sided (third party has shared information)"], ["One-sided (we have shared information)"]], position: 5, visible_in_portal: 1, required: true},
			{name: "Counter-party's country", label: "Counter-party's country", description: "", item: "Non-Disclosure Agreement Review (Vendor)", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1, required: true},
			{name: "Which of our affiliated companies is signing the NDA?", label: "Which of our affiliated companies is signing the NDA?", description: "", item: "Non-Disclosure Agreement Review (Vendor)", column_name: "string_ri_07", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},

			{name: "Name of the prospective vendor", label: "Name of the prospective vendor", description: "", item: "Proof of Concept Agreement Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Purpose of the POC", label: "Purpose of the POC", description: "", item: "Proof of Concept Agreement Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Business use-case", label: "Business use-case", description: "", item: "Proof of Concept Agreement Review (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Whose template are we using?", label: "Whose template are we using?", description: "", item: "Proof of Concept Agreement Review (Vendor)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Standard (our template)"], ["Shared by the counter-party"]], position: 4, visible_in_portal: 1, required: true},
			{name: "Vendor's region", label: "Vendor's region", description: "", item: "Proof of Concept Agreement Review (Vendor)", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 5, visible_in_portal: 1, required: true},
			{name: "Start date", label: "Start date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 6, visible_in_portal: 1, required: true, item: "Proof of Concept Agreement Review (Vendor)", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "End date", label: "End date", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 7, visible_in_portal: 1, required: true, item: "Proof of Concept Agreement Review (Vendor)", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "Which of our affiliated companies is signing the POC?", label: "Which of our affiliated companies is signing the POC?", description: "", item: "Proof of Concept Agreement Review (Vendor)", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 8, visible_in_portal: 1, required: true},

			{name: "Name of the vendor", label: "Name of the vendor", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s) to be subscribed", label: "Product(s) to be subscribed", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Detailed description of the use-case", label: "Detailed description of the use-case", item: "Master Services Agreement Review (Vendor)", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true},
			{name: "Contract value", label: "Contract value", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Whose template are we using?", label: "Whose template are we using?", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Standard (our template)"], ["Shared by the counter-party"]], position: 5, visible_in_portal: 1, required: true},
			{name: "Is it an existing vendor?", label: "Is it an existing vendor?", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 6, visible_in_portal: 1, required: true},
			{name: "Vendor's region", label: "Vendor's region", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},
			{name: "Please select the categories of information that we shall receive from the vendor", label: "Please select the categories of information that we shall receive from the vendor", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_06", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Name"], ["Email address"], ["IP address"], ["Others"]], position: 8, visible_in_portal: 1, required: true},
			{name: "Will the vendor work onsite or be remote?", label: "Will the vendor work onsite or be remote?", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_07", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Onsite"], ["Offsite"], ["Both"]], position: 9, visible_in_portal: 1, required: true},
			{name: "Which of our affiliated companies is signing the MSA?", label: "Which of our affiliated companies is signing the MSA?", description: "", item: "Master Services Agreement Review (Vendor)", column_name: "string_ri_08", field_type: "custom_text", col_type: "text", position: 10, visible_in_portal: 1, required: true},

			{name: "Name of the vendor", label: "Name of the vendor", description: "", item: "Amendment/Addendum (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Addendum/Amendment to which agreement?", label: "Addendum/Amendment to which agreement?", description: "", item: "Amendment/Addendum (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Details of changes required", label: "Details of changes required", description: "", item: "Amendment/Addendum (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Vendor's region", label: "Vendor's region", description: "", item: "Amendment/Addendum (Vendor)", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Does this have the approval of your department head?", label: "Does this have the approval of your department head?", description: "", item: "Amendment/Addendum (Vendor)", column_name: "string_ri_05", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(Yes No), position: 5, visible_in_portal: 1, required: true},

			{name: "Name of the vendor", label: "Name of the vendor", description: "", item: "Service Order Form/Change Order Form Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s) to be subscribed", label: "Product(s) to be subscribed", description: "", item: "Service Order Form/Change Order Form Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Vendor's region", label: "Vendor's region", description: "", item: "Service Order Form/Change Order Form Review (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Contract Value", label: "Contract Value", description: "", item: "Service Order Form/Change Order Form Review (Vendor)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},

			{name: "Name of the vendor", label: "Name of the vendor", description: "", item: "Statement of Work Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Service(s) to be procured", label: "Service(s) to be procured", description: "", item: "Statement of Work Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Vendor's region", label: "Vendor's region", description: "", item: "Statement of Work Review (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Contract Value", label: "Contract Value", description: "", item: "Statement of Work Review (Vendor)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},

			{name: "Name of the vendor", label: "Name of the vendor", description: "", item: "Online Terms Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s) to be subscribed", label: "Product(s) to be subscribed", description: "", item: "Online Terms Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Vendor's region", label: "Vendor's region", description: "", item: "Online Terms Review (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Contract Value", label: "Contract Value", description: "", item: "Online Terms Review (Vendor)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Which terms are they amenable to negotiate?", label: "Which terms are they amenable to negotiate?", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", choices: [["Ex: Terms of Service"], ["Privacy Policy"], ["Supplemtal Terms"]], position: 5, visible_in_portal: 1, required: true, item: "Online Terms Review (Vendor)"},

			{name: "Name of the vendor", label: "Name of the vendor", description: "", item: "Data Protection Addendum Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s) to be subscribed", label: "Product(s) to be subscribed", description: "", item: "Data Protection Addendum Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Vendor's region ", label: "Vendor's region ", description: "", item: "Data Protection Addendum Review (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Contract Value", label: "Contract Value", description: "", item: "Data Protection Addendum Review (Vendor)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Whose template are we using?", label: "Whose template are we using?", description: "", item: "Data Protection Addendum Review (Vendor)", column_name: "string_ri_04", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Standard (our template)"], ["Shared by the counter-party"]], position: 5, visible_in_portal: 1, required: true},
			{name: "What PII is involved?", label: "What PII is involved?", description: "", item: "Data Protection Addendum Review (Vendor)", column_name: "string_ri_05", field_type: "custom_text", col_type: "text", position: 6, visible_in_portal: 1, required: true},
			{name: "Where is our data hosted?", label: "Where is our data hosted?", description: "", item: "Data Protection Addendum Review (Vendor)", column_name: "string_ri_06", field_type: "custom_dropdown", col_type: "dropdown", choices: %w(EU NA), position: 7, visible_in_portal: 1, required: true},

			{name: "Nature of issue", label: "Nature of issue", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", choices: [["Request for Termination"], ["Recourse for Breach of Obligations"], ["Breach of Obligation"], ["Change in Party name"], ["Change in Terms (Commercial, Legal, Business)"], ["Renewal/Extension"], ["Recovery of Payments"]], position: 1, visible_in_portal: 1, required: true, item: "Contract Queries/Advisory (Vendor)"},
			{name: "Details", label: "Details", item: "Contract Queries/Advisory (Vendor)", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true},

			{name: "Name of the Vendor", label: "Name of the Vendor", description: "", item: "Online Terms Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s)", label: "Product(s)", description: "", item: "Online Terms Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Region", label: "Region", description: "", item: "Online Terms Review (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Deal Value", label: "Deal Value", description: "", item: "Online Terms Review (Vendor)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true},
			{name: "Which terms have they proposed a change to?", label: "Which terms have they proposed a change to?", column_name: "msf_01", field_type: "custom_multi_select_dropdown", col_type: "multi_select_dropdown", choices: [["Ex: Terms of Service"], ["Privacy Policy"], ["Supplemtal Terms"], ["Data Processing Addendum"], ["Professional Services Agreement"]], position: 5, visible_in_portal: 1, required: true, item: "Online Terms Review (Vendor)"},

			{name: "Name of the organization", label: "Name of the organization", description: "", item: "MOU Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Name of authorized representative", label: "Name of authorized representative", description: "", item: "MOU Request", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Job title", label: "Job title", description: "", item: "MOU Request", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Email", label: "Email", description: "", item: "MOU Request", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 4, visible_in_portal: 1, required: true},
			{name: "Contact Number", label: "Contact Number", description: "", item: "MOU Request", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 5, visible_in_portal: 1, required: true},
			{name: "Address of the organization", label: "Address of the organization", item: "MOU Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 6, visible_in_portal: 1, required: true},
			{name: "Background Information", label: "Background Information", item: "MOU Request", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 7, visible_in_portal: 1, required: true, placeholder: "State why this is important"},
			{name: "Purpose", label: "Purpose", item: "MOU Request", column_name: "text_ri_03", field_type: "custom_paragraph", col_type: "paragraph", position: 8, visible_in_portal: 1, required: true, placeholder: "State the goals of the partnership"},
			{name: "Roles and Responsibilities of both the partners", label: "Roles and Responsibilities of both the partners", item: "MOU Request", column_name: "text_ri_04", field_type: "custom_paragraph", col_type: "paragraph", position: 9, visible_in_portal: 1, required: true},
			{name: "Who will evaluate the effectiveness and adherence to the MOU?", label: "Who will evaluate the effectiveness and adherence to the MOU?", item: "MOU Request", column_name: "text_ri_05", field_type: "custom_paragraph", col_type: "paragraph", position: 10, visible_in_portal: 1, required: true},
			{name: "Start date", label: "Start date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 11, visible_in_portal: 1, required: true, item: "MOU Request", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},
			{name: "End date", label: "End date", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 12, visible_in_portal: 1, required: true, item: "MOU Request", field_options: {date_only: true, visible_in_portal: true, requester_can_edit: true, displayed_to_requester: true}},

			{name: "Names of other employees who are a part of the agreement", label: "Names of other employees who are a part of the agreement", description: "", item: "NDA Request", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Disclosure type", label: "Disclosure type", description: "", item: "NDA Request", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Mutual"], ["One-sided (third party has shared information)"], ["One-sided (we have shared information)"]], position: 2, visible_in_portal: 1, required: true},
			{name: "Third-party category", label: "Third-party category", item: "NDA Request", column_name: "string_ri_03", field_type: "custom_dropdown", col_type: "dropdown", choices: [["Vendor"], ["Partner"], ["Customer"]], position: 3, visible_in_portal: 1, required: true},
			{name: "Legal name", label: "Legal name", description: "", item: "NDA Request", column_name: "string_ri_04", field_type: "custom_text", col_type: "custom_text", position: 4, visible_in_portal: 1, required: true},
			{name: "Email", label: "Email", description: "", item: "NDA Request", column_name: "string_ri_05", field_type: "custom_text", col_type: "custom_text", position: 5, visible_in_portal: 1, required: true},
			{name: "Address", label: "Address", description: "", item: "NDA Request", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 6, visible_in_portal: 1, required: true},
			{name: "Phone", label: "Phone", description: "", item: "NDA Request", column_name: "string_ri_06", field_type: "custom_text", col_type: "text", position: 7, visible_in_portal: 1, required: true},
			{name: "List of signatories from the third-party", label: "List of signatories from the third-party", description: "", item: "NDA Request", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 8, visible_in_portal: 1, required: true, placeholder: "Please share their names and job titles" },
			{name: "Description of information that has been exchanged", label: "Description of information that has been exchanged", description: "", item: "NDA Request", column_name: "text_ri_03", field_type: "custom_paragraph", col_type: "paragraph", position: 9, visible_in_portal: 1, required: true},
			{name: "Purpose of exchanging information", label: "Purpose of exchanging information", description: "", item: "NDA Request", column_name: "text_ri_04", field_type: "custom_paragraph", col_type: "paragraph", position: 10, visible_in_portal: 1, required: true},
			{name: "Any additional details", label: "Any additional details", description: "", item: "NDA Request", column_name: "text_ri_05", field_type: "custom_paragraph", col_type: "paragraph", position: 11, visible_in_portal: 1, required: false},

			{name: "Name of the vendor", label: "Name of the vendor", description: "", item: "Online Terms - Review (Vendor)", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Product(s) to be subscribed", label: "Product(s) to be subscribed", description: "", item: "Online Terms - Review (Vendor)", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 2, visible_in_portal: 1, required: true},
			{name: "Vendor's region", label: "Vendor's region", description: "", item: "Online Terms - Review (Vendor)", column_name: "string_ri_03", field_type: "custom_text", col_type: "text", position: 3, visible_in_portal: 1, required: true},
			{name: "Contract value", label: "Contract value", description: "", item: "Online Terms - Review (Vendor)", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 4, visible_in_portal: 1, required: true}
	]
  end

  def self.all_purpose_catalog_item_fields
		[
    	{name: "Campaign details", label: "Campaign details", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 1, visible_in_portal: 1, required: true, item: "Email Marketing"},
    	{name: "Proposed date", label: "Proposed date", column_name: "string_ri_01", field_type: "custom_text", col_type: "custom_text", position: 2, visible_in_portal: 1, required: true, item: "Email Marketing"},
    	{name: "Recipient details", label: "Recipient details", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Email Marketing"},

    	{name: "Website link", label: "Website link", column_name: "string_ri_01", field_type: "custom_url", col_type: "url", position: 1, visible_in_portal: 1, required: true, item: "Update Webpage Content"},
    	{name: "Content", label: "Content", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 2, visible_in_portal: 1, required: true, item: "Update Webpage Content"},
    	{name: "Reason for change", label: "Reason for change", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 3, visible_in_portal: 1, required: true, item: "Update Webpage Content"},

    	{name: "Event Name", label: "Event Name", column_name: "string_ri_01", field_type: "custom_text", col_type: "custom_text", position: 1, visible_in_portal: 1, required: true, item: "Event Registration"},
    	{name: "Location", label: "Location", column_name: "string_ri_02", field_type: "custom_text", col_type: "custom_text", position: 2, visible_in_portal: 1, required: true, item: "Event Registration"},
    	{name: "Date", label: "Date", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true, item: "Event Registration"},
    	{name: "Event details", label: "Event details", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1, required: true, item: "Event Registration"},

			{name: "Name", label: "Name", description: "", item: "Book Travel Accomodation", column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Email", label: "Email", description: "", item: "Book Travel Accomodation", column_name: "string_ri_02", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "Phone", label: "Phone", description: "", item: "Book Travel Accomodation", column_name: "integer_ri_01", field_type: "custom_number", col_type: "number", position: 1, visible_in_portal: 1, required: true},
			{name: "Location", label: "Location", description: "", item: "Book Travel Accomodation", column_name: "string_ri_04", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1, required: true},
			{name: "From", label: "From", description: "", item: "Book Travel Accomodation", column_name: "datetime_ri_01", field_type: "custom_date", col_type: "date", position: 2, visible_in_portal: 1, required: true},
			{name: "To", label: "To", description: "", item: "Book Travel Accomodation", column_name: "datetime_ri_02", field_type: "custom_date", col_type: "date", position: 3, visible_in_portal: 1, required: true},
			{name: "Additional Details", label: "Additional Details", item: "Book Travel Accomodation", column_name: "text_ri_01", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1},
			{name: "Preferences", label: "Preferences", item: "Book Travel Accomodation", column_name: "text_ri_02", field_type: "custom_paragraph", col_type: "paragraph", position: 4, visible_in_portal: 1},

			{name: "Memory", label: "Memory", description: "", item: "Purchase New Office Desktop", column_name: "string_ri_01", field_type: "custom_dropdown", col_type: "dropdown", choices: [["4 GB"], ["8 GB"]], position: 1, visible_in_portal: 1},
			{name: "Disk Space", label: "Disk Space", description: "", item: "Purchase New Office Desktop", column_name: "string_ri_02", field_type: "custom_dropdown", col_type: "dropdown", choices: [["250 GB"], ["500 GB"]], position: 2, visible_in_portal: 1}

    ]
  end

  def self.data_source_field_option
  	{ visible_in_agent_portal: true, pdf: true, required_for_create: false, visible_in_portal: true, link: '/lookup_choices', visible_in_public: false, required_for_closure: false, requester_can_edit: true, conditions: "{\"agent\":[],\"requester\":[]}", same_as_agent: true, displayed_to_requester: true, data_source: LookupFields::Constants::DATA_SOURCES_BY_TOKEN[:all_users]}
  end

  def self.seed_multi_level_category_and_item?
	Account.current.itsm_category_hierarchy? && NewFeature.greater_than?(:service_catalog_seed_v2, Account.current.id)
  end
end

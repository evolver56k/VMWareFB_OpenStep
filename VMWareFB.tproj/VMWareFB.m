/*
 * Copyright (c) 2002 by Atomic Object LLC
 * All rights reserved.
 *
 * VMWareFB.m -- driver for VMWare display driver
 *
 * Created by Bill Bereza 2001/01/17
 * $Id: VMWareFB.m,v 1.2 2002/02/14 22:37:38 bereza Exp $
 */

#import "VMWareFB.h"
#import <driverkit/i386/IOPCIDeviceDescription.h>
#import <driverkit/i386/IOPCIDirectDevice.h>
#include <stdio.h>
#include <strings.h>  // For bzero

// =============================================================================
// LOGGING - Uses simple VMLog macro from header (VMLog = IOLog)
// =============================================================================

// =============================================================================
// DISPLAY MODE DEFINITIONS  
// =============================================================================

/* The frameBuffer field is initialized to 0 since it's determined at
 * runtime. The parameters field is left at 0.
 *
 * This is the table of all _possible_ modes this driver supports.
 * Based on the capabilities returned from the device, a specific
 * mode will be selected.
 *
 * Depth will always be ignored, and automatically set to whatever
 * the VMWare device reports. All the listed modes below are for
 * 32-bit depth, while should let selectMode:count:valid: pick
 * the right mode based on the resolution selected by the user.
 */
static const IODisplayInfo modeTable[] = {
	{
		/* 640 x 480, RGB:888/32 */
		640, 480, 640, 2560, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 800 x 600, RGB:888/32 */
		800, 600, 800, 3200, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1024 x 768, RGB:888/32 */
		1024, 768, 1024, 4096, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1152 x 864, RGB:888/32 */
		1152, 864, 1152, 4608, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1280 x 720, RGB:888/32 */
		1280, 720, 1280, 5120, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1280 x 768, RGB:888/32 */
		1280, 768, 1280, 5120, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1280 x 800, RGB:888/32 */
		1280, 800, 1280, 5120, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1280 x 960, RGB:888/32 */
		1280, 960, 1280, 5120, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1280 x 1024, RGB:888/32 */
		1280, 1024, 1280, 5120, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1366 x 768, RGB:888/32 */
		1366, 768, 1366, 5464, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1440 x 900, RGB:888/32 */
		1440, 900, 1440, 5760, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1600 x 1200, RGB:888/32 */
		1600, 1200, 1600, 6400, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1680 x 1050, RGB:888/32 */
		1680, 1050, 1680, 6720, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1920 x 1080, RGB:888/32 */
		1920, 1080, 1920, 7680, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 1920 x 1200, RGB:888/32 */
		1920, 1200, 1920, 7680, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 2560 x 1440, RGB:888/32 */
		2560, 1440, 2560, 10240, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
	,
	{
		/* 2560 x 1600, RGB:888/32 */
		2560, 1600, 2560, 10240, 60, 0,
		IO_24BitsPerPixel, IO_RGBColorSpace, "--------RRRRRRRRGGGGGGGGBBBBBBBB",
		0, 0
	}
};

#define modeTableCount (sizeof(modeTable) / sizeof(IODisplayInfo))

#define defaultMode 0;

// =============================================================================
// IMPLEMENTATION
// =============================================================================

@implementation VMWareFB

// =============================================================================
// CONFIGURATION PARSING
// =============================================================================

/*
 * Parse debug, verbose, and acceleration settings from the configuration table.
 * Returns YES if successful, NO if critical settings are missing.
 */
- (BOOL)parseConfigurationFlags: (id)deviceDescription
{
	IOConfigTable *configuration;
	const char *debugString;
	const char *verboseString;
	const char *accelString;
	
	// Initialize flags to default values
	debugFlag = NO;
	verboseFlag = NO;
	acceleration = NO_ACCELERATION;
	
	configuration = [deviceDescription configTable];
	if (!configuration) {
		IOLog("VMWareFB: ERROR - No configuration table found\n");
		return NO;
	}
	
	// Parse Debug flag
	debugString = [configuration valueForStringKey: "Debug"];
	debugFlag = (debugString != NULL && 
		(!strcmp(debugString, "yes") || !strcmp(debugString, "true") || !strcmp(debugString, "1")));
	
	// Parse Verbose flag
	verboseString = [configuration valueForStringKey: "Verbose"];
	verboseFlag = (verboseString != NULL && 
		(!strcmp(verboseString, "yes") || !strcmp(verboseString, "true") || !strcmp(verboseString, "1")));
	
	// Log flag status
	if (debugFlag) {
		IOLog("VMWareFB DEBUG: Debug mode enabled\n");
	}
	if (verboseFlag) {
		IOLog("VMWareFB: Verbose mode enabled\n");
	}
	
	// Parse acceleration setting
	accelString = [configuration valueForStringKey: VMACCELERATION_KEY];
	/* VMDebug: Looking for acceleration key */
	VMLog("VMWareFB: Found acceleration string: '%s'\n", accelString ? accelString : "NULL");
	
	if (accelString != NULL) {
		/* VMDebug: Parsing acceleration string */
		
		if (!strcmp(VMACCELERATION_NONE, accelString)) {
			/* VMDebug: Matched NONE acceleration */
			acceleration = NO_ACCELERATION;
		}
		else if (!strcmp(VMACCELERATION_FIFO, accelString)) {
			/* VMDebug: Matched FIFO acceleration */
			acceleration = FIFO_ACCELERATION;
		}
		else if (!strcmp(VMACCELERATION_CURSOR, accelString)) {
			/* VMDebug: Matched CURSOR acceleration */
			// Check cursor capability during device initialization
			acceleration = CURSOR_ACCELERATION;
		}
		else if (!strcmp(VMACCELERATION_BOTH, accelString)) {
			/* VMDebug: Matched BOTH acceleration */
			// Check capabilities during device initialization
			acceleration = BOTH_ACCELERATION;
		}
		else {
			IOLog("VMWareFB: WARNING - Unknown acceleration value '%s', using None\n", accelString);
			acceleration = NO_ACCELERATION;
		}
	}
	else {
		VMLog("VMWareFB: No acceleration string found in config\n");
		acceleration = NO_ACCELERATION;
	}
	
	return YES;
}

/*
 * Initialize communication with the VMware device and read capabilities.
 * Returns YES if successful, NO on failure.
 */
- (BOOL)initializeVMwareDevice: (id)deviceDescription
{
	int maxWidth, maxHeight;
	
	// Get the index and value registers 
	if ([VMWareFB getIndexRegister: &indexReg 
	                valueRegister: &valueReg
	         withDeviceDescription: deviceDescription] != IO_R_SUCCESS) {
		IOLog("VMWareFB: ERROR - Failed to get index and value registers\n");
		return NO;
	}
	
	// Read device capabilities
	maxWidth = [self readRegister: SVGA_REG_MAX_WIDTH];
	maxHeight = [self readRegister: SVGA_REG_MAX_HEIGHT];
	vmwareCapability = [self readRegister: SVGA_REG_CAPABILITIES];
	
	VMLog("VMWareFB: capabilities: maxWidth=%d, maxHeight=%d, vmwareCapability=0x%08x\n",
		maxWidth, maxHeight, vmwareCapability);
	
	// Log detailed capability information
	VMLog("Detailed capabilities:\n");
	VMLog("  RECT_FILL: %s\n", (vmwareCapability & SVGA_CAP_RECT_FILL) ? "YES" : "NO");
	VMLog("  RECT_COPY: %s\n", (vmwareCapability & SVGA_CAP_RECT_COPY) ? "YES" : "NO");
	VMLog("  RECT_PAT_FILL: %s\n", (vmwareCapability & SVGA_CAP_RECT_PAT_FILL) ? "YES" : "NO");
	VMLog("  OFFSCREEN: %s\n", (vmwareCapability & SVGA_CAP_OFFSCREEN) ? "YES" : "NO");
	VMLog("  RASTER_OP: %s\n", (vmwareCapability & SVGA_CAP_RASTER_OP) ? "YES" : "NO");
	VMLog("  CURSOR: %s\n", (vmwareCapability & SVGA_CAP_CURSOR) ? "YES" : "NO");
	VMLog("  CURSOR_BYPASS: %s\n", (vmwareCapability & SVGA_CAP_CURSOR_BYPASS) ? "YES" : "NO");
	VMLog("  CURSOR_BYPASS_2: %s\n", (vmwareCapability & SVGA_CAP_CURSOR_BYPASS_2) ? "YES" : "NO");
	VMLog("  8BIT_EMULATION: %s\n", (vmwareCapability & SVGA_CAP_8BIT_EMULATION) ? "YES" : "NO");
	VMLog("  ALPHA_CURSOR: %s\n", (vmwareCapability & SVGA_CAP_ALPHA_CURSOR) ? "YES" : "NO");
	
	// Validate acceleration settings against device capabilities
	if ((acceleration == CURSOR_ACCELERATION || acceleration == BOTH_ACCELERATION) &&
		!(vmwareCapability & SVGA_CAP_CURSOR)) {
		IOLog("VMWareFB: WARNING - Cursor acceleration requested but not supported by device\n");
		if (acceleration == CURSOR_ACCELERATION) {
			acceleration = NO_ACCELERATION;
		} else {
			acceleration = FIFO_ACCELERATION; // Fallback to FIFO only
		}
	}
	
	// Report guest OS to VMware device
	[self writeRegister: SVGA_REG_GUEST_ID value: GUEST_OS_OTHER];
	
	return YES;
}

// =============================================================================
// DEVICE INITIALIZATION  
// =============================================================================

/*
 * Probe for existence of the VMWare device.
 * (Legacy FB memory range 0x7EFC0000 - 7FFC0000)
 *
 * This method performs the following steps:
 *
 * 1. Get PCI configuration information for the device. Use
 * getPCIConfig to get the base address.
 * 
 * 2. Use the PCI chiptype to decide if the device is a 0710 legacy
 * chipset to get the index and value registers. Store index and value
 * registers.  (SVGA_INDEX_PORT, SVGA_VALUE_PORT)
 * 
 * 3. Get the VMWare ID using getVMWareSVGAID(). If the id is
 *    SVGA_ID_INVALID or SVGA_ID_0, return NO.  (SVGA_REG_ID)
 *
 * 4. Read the frame buffer start and size the registers,
 * SVGA_REG_FB_START, SVGA_REG_FB_SIZE.  Set the framebuffer memory
 * range on the IODeviceDesciption with setMemoryRangeList:num: to set
 * the 0th memory range.  (SVGA_REG_FB_START, SVGA_REG_FB_SIZE)
 *
 * 5. Read the fifo memory start and size the registers,
 * SVGA_REG_MEM_START, SVGA_REG_MEM_SIZE.  Set the framebuffer memory
 * range on the IODeviceDesciption with setMemoryRangeList:num: to set
 * the 1th memory range.  (SVGA_REG_MEM_START, SVGA_REG_MEM_SIZE)
 *
 * 6. alloc an instance and call initFromDeviceDescription:
 *
 * 7. Return YES if initFromDeviceDescription: is successful return
 * YES, otherwise return NO.  
 */
+ (BOOL)probe: deviceDescription
{
	uint16 indexRegister, valueRegister;	/* index and value registers */
	uint32 id;					/* SVGA ID of vmware device */
	CARD32 physicalMemoryBase;	/* frame buffer start */
	CARD32 physicalMemorySize;	/* frame buffer size */
	// 2002-02-13 removed
	//CARD32 fifoBase;			/* FIFO start */
	//CARD32 fifoSize;			/* FIFO size */
	int numRanges;				/* number of memory ranges */
	IORange *oldRange, newRange[3];	/* Memory ranges. Should always be
																	 * 3. This will be checked.
																	 */
	VMWareFB *newDriver;					// instance of VMWareFB driver

	if( [ VMWareFB getIndexRegister: &indexRegister valueRegister: &valueRegister
						 withDeviceDescription: deviceDescription ]
		!= IO_R_SUCCESS) 
	{
		IOLog("VMWareFB: problem getting index and value registers.\n");
		return NO;
	}
	
	IOLog("VMWare SVGA regs at (0x%04x, 0x%04x)\n",
		indexRegister, valueRegister);
	
	// Get the ID of the version of the VMWare device
	id = [VMWareFB getVMwareSVGAIDAtIndexRegister: indexRegister valueRegister: valueRegister];
	
	// don't support version 0 or INVALID 
	if ( id == SVGA_ID_0 || id == SVGA_ID_INVALID ) {
		IOLog("VMWareFB: No supported VMWare SVGA found (read ID 0x%08x).\n", id);
		return NO;
	}
	
	// Get the start and size of the frame buffer in physical memory
	physicalMemoryBase = vmwareReadReg(indexRegister, valueRegister, SVGA_REG_FB_START);
	physicalMemorySize = vmwareReadReg(indexRegister, valueRegister, SVGA_REG_FB_SIZE);

	// 2002-02-13 not using fifo
	// Get the start and size of the command FIFO in physical memory
	//fifoBase = vmwareReadReg(indexRegister, valueRegister, SVGA_REG_MEM_START);
	//fifoSize = vmwareReadReg(indexRegister, valueRegister, SVGA_REG_MEM_SIZE);

	VMLog("VMWareFB: framebuffer range: 0x%08x-0x%08x\n", 
		physicalMemoryBase,
		physicalMemoryBase + physicalMemorySize);

	VMLog("VMWareFB: framebuffer size: 0x%08x\n",
		physicalMemorySize);
	
	//VMLog("VMWareFB: fifo address: 0x%08x\n",
	//	fifoBase);
	
	// get the existing array of memory ranges
	oldRange = [deviceDescription memoryRangeList];
	numRanges = [deviceDescription numMemoryRanges];
	if (numRanges == 3) {
    int     ret;
    int     i;
		
    /* replace the address */
    for (i = 0; i < numRanges; i++) {
			newRange[i] = oldRange[i];
    }
    // frame buffer
    newRange[0].start = physicalMemoryBase;
    newRange[0].size = physicalMemorySize;
		// 2002-02-13 removed fifo uses
    // command fifo
    //newRange[1].start = fifoBase;
    //newRange[1].size = fifoSize;
 
    ret = [deviceDescription setMemoryRangeList:newRange num:3];
    if (ret) {
			/* can't set to new memory range */
			IOLog("%s: Can't set memory range, using default.\n",
				[self name]);
			for (i = 0; i < numRanges; i++) {
				newRange[i] = oldRange[i];
			}

			physicalMemoryBase = newRange[0].start;
			physicalMemorySize = newRange[0].size;
			
			//fifoBase = newRange[1].start;
			//fifoSize = newRange[1].size;
			
			ret = [deviceDescription setMemoryRangeList:newRange
															 num:3];
			if (ret) {
				/* can't set to old range-->major problem! */
				IOLog("%s: Can't set to default range either!\n",
					[self name]);
				return NO;
			}
		}
	} else {
		IOLog("%s: Incorrect number of address ranges: %d.\n",
			[self name], numRanges);
		return NO;
	}

	// 2002-02-14: Maybe we should just return [super probe] here?
	
	newDriver = [[self alloc] initFromDeviceDescription: deviceDescription ];
	
	if(newDriver == NULL) 
	{
		IOLog("VMWareFB probe: problem initializing instance.\n");
		return NO;
	}

	[newDriver setDeviceKind: "Linear Framebuffer"];
	[newDriver registerDevice];

	IOLog("VMWareFB: display initialized and ready to go.\n");
	return YES;
}

/*
 * Initialize the the device driver, and Driver instance.
 *
 * 0. Call [super init...]
 * 
 * 1. Map the frame buffer and and command FIFO into memory.
 *    (SVGA_REG_FB_START, SVGA_REG_FB_SIZE, SVGA_REG_MEM_START,
 *     SVGA_REG_MEM_SIZE)
 * 
 * 2. Get the device capabilities and frame buffer dimensions.
 *    Set boolean capability i-vars to values.
 *    (SVGA_REG_CAPABILITIES, SVGA_REG_MAX_WIDTH, SVGA_REG_MAX_HEIGHT,
 *     SVGA_REG_HOST_BITS_PER_PIXEL -or- SVGA_REG_BITS_PER_PIXEL)
 *    (If SVGA_CAP_8BIT_EMULATIONS is not set, then it is possible that
 *     SVGA_REG_HOST_BITS_PER_PIXEL does not exist and
 *     SVGA_REG_BITS_PER_PIXEL should be read instead.)
 *
 * 3. Report the Guest Operating System. (SVGA_REG_GUEST_ID)
 *
 * 4. Call selectMode:count:valid: to select the display mode.
 *
 * 5. Get displayInfo and set it up using selected mode and
 * framebuffer address. Using returned capabilities. (See IODisplay
 * displayInfo method docs). Do not actually enable SVGA.
 * That happens when enterLinearMode is called.
 *
 * 6. Set the mode.
 * 	  Set SVGA_REG_WIDTH, SVGA_REG_HEIGHT, SVGA_REG_BITS_PER_PIXEL
 *	  Read SVGA_REG_FB_OFFSET
 *	  (SVGA_REG_FB_OFFSET is the offset from SVGA_REG_FB_START of the
 *	   visible portion of the frame buffer)
 *	  Read SVGA_REG_BYTES_PER_LINE, SVGA_REG_DEPTH, SVGA_REG_PSEUDOCOLOR,
 *	  SVGA_REG_RED_MASK, SVGA_REG_GREEN_MASK, SVGA_REG_BLUE_MASK
 */
/*
 * Initialize the VMware framebuffer driver instance.
 * 
 * This method coordinates the initialization sequence:
 * 1. Parse configuration flags (debug, verbose, acceleration)
 * 2. Initialize VMware device communication  
 * 3. Set up display mode and capabilities
 * 4. Map framebuffer memory
 * 5. Initialize acceleration if enabled
 */
- initFromDeviceDescription: deviceDescription
{
	IOLog("VMWareFB: initFromDeviceDescription.\n");

	// Call superclass initialization
	if ([super initFromDeviceDescription:deviceDescription] == nil) {
		return [super free];
	}

	// Initialize instance variables
	fifo = NULL;
	
	// Parse configuration settings from Default.table
	if (![self parseConfigurationFlags: deviceDescription]) {
		IOLog("VMWareFB: ERROR - Failed to parse configuration\n");
		return [super free];
	}
	
	// Initialize VMware device and get capabilities
	if (![self initializeVMwareDevice: deviceDescription]) {
		IOLog("VMWareFB: ERROR - Failed to initialize VMware device\n");
		return [super free];
	}
	
	// Set up display mode based on device capabilities
	if (![self setupDisplayMode]) {
		IOLog("VMWareFB: ERROR - Failed to set up display mode\n");
		return [super free];
	}
	
	// Map framebuffer memory
	if (![self mapFramebufferMemory: deviceDescription]) {
		IOLog("VMWareFB: ERROR - Failed to map framebuffer memory\n");
		return [super free];
	}
	
	// Initialize FIFO acceleration if requested
	if (![self initializeFIFOAcceleration]) {
		IOLog("VMWareFB: ERROR - Failed to initialize FIFO acceleration\n");
		return [super free];
	}
	
	IOLog("VMWareFB: initialized.\n");
	[self logInfo];
	
	return self;
}

/*
 * Set up display mode based on device capabilities and user configuration.
 * This includes mode selection, pixel format configuration, and color masks.
 */
- (BOOL)setupDisplayMode
{
	IODisplayInfo *displayInfo;
	BOOL validModes[modeTableCount];
	int loop;
	int bitsPerPixel, depth;
	CARD32 redMask, greenMask, blueMask;
	int bytesPerLine;
	IOPixelEncoding pixelEncoding;
	
	// Find all valid display modes based on device capabilities
	int maxWidth = [self readRegister: SVGA_REG_MAX_WIDTH];
	int maxHeight = [self readRegister: SVGA_REG_MAX_HEIGHT];
	
	for (loop = 0; loop < modeTableCount; loop++) {
		if (modeTable[loop].width <= maxWidth && modeTable[loop].height <= maxHeight) {
			validModes[loop] = TRUE;
		} else {
			validModes[loop] = FALSE;
		}
	}

	// Select the best mode from available options
	selectedMode = [self selectMode:modeTable count:modeTableCount valid:validModes];
	if (selectedMode < 0) {
		IOLog("VMWareFB: ERROR - No valid display modes found\n");
		return NO;
	}

	// Configure the display info structure
	displayInfo = [self displayInfo];
	*displayInfo = modeTable[selectedMode];

	// Enable device and set display dimensions
	[self writeRegister: SVGA_REG_ENABLE value: 1];
	[self writeRegister: SVGA_REG_WIDTH value: displayInfo->width];
	[self writeRegister: SVGA_REG_HEIGHT value: displayInfo->height];

	// Handle bits per pixel configuration
	if (vmwareCapability & SVGA_CAP_8BIT_EMULATION) {
		VMLog("VMWareFB: SVGA_CAP_8BIT_EMULATION: bits-per-pixel == host-bits-per-pixel\n");
		bitsPerPixel = [self readRegister: SVGA_REG_HOST_BITS_PER_PIXEL];
		
		if (bitsPerPixel != 8 && bitsPerPixel != 16 && bitsPerPixel != 32) {
			IOLog("VMWareFB: using 8 bit emulation because host bpp [%d] is unsupported\n", bitsPerPixel);
			bitsPerPixel = 8;
		}
		[self writeRegister: SVGA_REG_BITS_PER_PIXEL value: bitsPerPixel];
	} else {
		bitsPerPixel = [self readRegister: SVGA_REG_BITS_PER_PIXEL];
	}

	// Re-read values after configuration
	bitsPerPixel = [self readRegister: SVGA_REG_BITS_PER_PIXEL];
	depth = [self readRegister: SVGA_REG_DEPTH];
	bytesPerLine = [self readRegister: SVGA_REG_BYTES_PER_LINE];
	redMask = [self readRegister: SVGA_REG_RED_MASK];
	greenMask = [self readRegister: SVGA_REG_GREEN_MASK];
	blueMask = [self readRegister: SVGA_REG_BLUE_MASK];

	VMLog("VMWareFB: Display mode: %dx%d, %d bpp, depth %d\n", 
		displayInfo->width, displayInfo->height, bitsPerPixel, depth);

	// Validate bits per pixel
	if (bitsPerPixel != 8 && bitsPerPixel != 16 && bitsPerPixel != 32) {
		IOLog("VMWareFB: ERROR - Unsupported bits per pixel [%d]\n", bitsPerPixel);
		return NO;
	}

	// Handle depth adjustments for compatibility
	if (depth == 16 && bitsPerPixel == 16 && vmwareCalculateWeight(redMask) == 5) {
		depth = 15;  // Convert 16-bit RGB555 to depth 15
	}
	if (depth == 32 && bitsPerPixel == 32) {
		depth = 24;  // Convert 32-bit to depth 24
	}

	// Set display info parameters
	displayInfo->rowBytes = bytesPerLine;

	// Map depth to IOBitsPerPixel values
	switch (depth) {
		case 8:  displayInfo->bitsPerPixel = IO_8BitsPerPixel; break;
		case 12: displayInfo->bitsPerPixel = IO_12BitsPerPixel; break;
		case 15:
		case 16: 
			VMLog("VMWareFB: Using 15-bit mode for 16-bit depth\n");
			displayInfo->bitsPerPixel = IO_15BitsPerPixel; 
			break;
		case 24: displayInfo->bitsPerPixel = IO_24BitsPerPixel; break;
		default:
			IOLog("VMWareFB: ERROR - Unsupported depth [%d]\n", depth);
			return NO;
	}

	// Set pixel encoding - this is crucial for proper display
	if (![self setPixelEncoding:pixelEncoding bitsPerPixel:bitsPerPixel redMask:redMask greenMask:greenMask blueMask:blueMask]) {
		VMLog("VMWareFB: Failed to set pixel encoding\n");
		return NO;
	}

	VMLog("VMWareFB: Pixel encoding [%s]\n", displayInfo->pixelEncoding);
	
	return YES;
}

/*
 * Map framebuffer memory and FIFO memory for acceleration modes.
 * This handles both the main framebuffer and FIFO command buffer mapping.
 */
- (BOOL)mapFramebufferMemory: (id)deviceDescription
{
	IODisplayInfo *displayInfo;
	const IORange *range;
	int numRanges, i;
	CARD32 fifoPhysAddr, fifoSize;
	vm_address_t fifoVirtAddr;
	
	displayInfo = [self displayInfo];
	
	// Get memory ranges from device description
	range = [deviceDescription memoryRangeList];
	numRanges = [deviceDescription numMemoryRanges];
	
	VMLog("VMWareFB: Available memory ranges: %d\n", numRanges);
	for (i = 0; i < numRanges; i++) {
		VMLog("VMWareFB: Range %d: 0x%08x-0x%08x (size: 0x%08x)\n", 
			i, range[i].start, range[i].start + range[i].size, range[i].size);
	}
	
	// Map framebuffer memory (range 0 is always the framebuffer)
	if ([self mapMemoryRange: FB_MEMRANGE 
		to: (vm_address_t *) &(displayInfo->frameBuffer) 
		findSpace: YES 
		cache: IO_DISPLAY_CACHE_WRITETHROUGH] != IO_R_SUCCESS) {
		IOLog("VMWareFB: ERROR - Failed to map framebuffer memory\n");
		return NO;
	}

	if (displayInfo->frameBuffer == 0) {
		IOLog("VMWareFB: ERROR - Framebuffer mapping returned NULL\n");
		return NO;
	}

	VMLog("VMWareFB: Framebuffer mapped at virtual address 0x%08x\n", 
		(unsigned int)displayInfo->frameBuffer);

	// Map FIFO memory for acceleration modes that need it
	if (acceleration == FIFO_ACCELERATION || acceleration == BOTH_ACCELERATION) {
		// Get FIFO address from VMware SVGA registers
		fifoPhysAddr = [self readRegister: SVGA_REG_MEM_START];
		fifoSize = [self readRegister: SVGA_REG_MEM_SIZE];
		
		VMLog("VMWareFB: FIFO physical address: 0x%08x, size: 0x%08x\n", fifoPhysAddr, fifoSize);
		
		if (fifoPhysAddr != 0 && fifoSize > 0) {
			// Use mapFrameBufferAtPhysicalAddress to map the FIFO memory
			fifoVirtAddr = [self mapFrameBufferAtPhysicalAddress: fifoPhysAddr 
																  length: fifoSize];
			
			if (fifoVirtAddr != 0) {
				fifo = (volatile CARD32 *)fifoVirtAddr;
				VMLog("VMWareFB: FIFO memory mapped successfully at virtual 0x%08x\n", 
					(unsigned int)fifoVirtAddr);
			} else {
				IOLog("VMWareFB: WARNING - Failed to map FIFO memory at physical 0x%08x\n", fifoPhysAddr);
				fifo = NULL;
				// Don't fail completely - we can still work without FIFO acceleration
				if (acceleration == FIFO_ACCELERATION) {
					acceleration = NO_ACCELERATION;
				} else if (acceleration == BOTH_ACCELERATION) {
					acceleration = CURSOR_ACCELERATION;
				}
			}
		} else {
			IOLog("VMWareFB: WARNING - Invalid FIFO address (0x%08x) or size (0x%08x)\n", 
				fifoPhysAddr, fifoSize);
			fifo = NULL;
			// Fallback to non-FIFO modes
			if (acceleration == FIFO_ACCELERATION) {
				acceleration = NO_ACCELERATION;
			} else if (acceleration == BOTH_ACCELERATION) {
				acceleration = CURSOR_ACCELERATION;
			}
		}
	} else {
		fifo = NULL;
		VMLog("VMWareFB: FIFO memory not needed for current acceleration mode\n");
	}
	
	return YES;
}

/*
 * Initialize FIFO acceleration if enabled and supported.
 * This sets up the FIFO command buffer for hardware-accelerated graphics operations.
 */
- (BOOL)initializeFIFOAcceleration
{
	int localMin;
	unsigned long localFifoLength;  // Renamed to avoid hiding instance variable
	IODisplayInfo *displayInfo;
	int fbSize;
	
	// Log the final acceleration selection
	switch (acceleration) {
		case NO_ACCELERATION:
			VMLog("VMWareFB: NO acceleration enabled\n");
			break;
		case FIFO_ACCELERATION:
			VMLog("VMWareFB: FIFO acceleration (FIFO only) enabled\n");
			break;
		case CURSOR_ACCELERATION:
			VMLog("VMWareFB: CURSOR acceleration only enabled\n");
			break;
		case BOTH_ACCELERATION:
			VMLog("VMWareFB: BOTH acceleration (FIFO + CURSOR) enabled\n");
			break;
	}

	// Initialize FIFO if we have FIFO-based acceleration and the memory is mapped
	if ((acceleration == FIFO_ACCELERATION || acceleration == BOTH_ACCELERATION) && fifo != NULL) {
		localMin = 4;  // Basic FIFO has 4 control registers
		
		VMLog("VMWareFB: Initializing FIFO acceleration\n");
		
		// Get FIFO size and initialize
		localFifoLength = [self readRegister: SVGA_REG_MEM_SIZE] & ~3;
		
		// Proper synchronization sequence from modern driver
		// Wait for any pending operations to complete before reconfiguring
		[self writeRegister: SVGA_REG_SYNC value: 1];
		while ([self readRegister: SVGA_REG_BUSY]) {
			// Wait for device to become ready
		}
		
		[self writeRegister: SVGA_REG_CONFIG_DONE value: 0];  // Disable first
		
		// Set FIFO boundaries - based on modern VMware driver
		fifo[SVGA_FIFO_MIN] = localMin * sizeof(CARD32);     // Start after min registers
		fifo[SVGA_FIFO_MAX] = localFifoLength;          // End of FIFO memory
		fifo[SVGA_FIFO_NEXT_CMD] = localMin * sizeof(CARD32); // Next command position
		fifo[SVGA_FIFO_STOP] = localMin * sizeof(CARD32);     // Current read position
		
		// Enable FIFO processing
		[self writeRegister: SVGA_REG_CONFIG_DONE value: 1];
		
		VMLog("VMWareFB: FIFO acceleration enabled (length=0x%lx, min=0x%x)\n", 
			localFifoLength, localMin * sizeof(CARD32));
			
		// Initialize framebuffer to black for normal display system
		displayInfo = [self displayInfo];
		if (displayInfo && displayInfo->frameBuffer) {
			fbSize = displayInfo->rowBytes * displayInfo->height;
			VMLog("VMWareFB: Clearing framebuffer (%d bytes)\n", fbSize);
			bzero(displayInfo->frameBuffer, fbSize);
			
			VMLog("VMWareFB: Framebuffer cleared and ready for window server\n");
			
			// Send update to make sure the clear is visible
			[self updateFullScreen];
		}
		
		VMLog("VMWareFB: FIFO acceleration initialized and ready\n");
	} else if (acceleration == FIFO_ACCELERATION || acceleration == BOTH_ACCELERATION) {
		// FIFO acceleration was requested but failed to initialize
		VMLog("VMWareFB: FIFO acceleration disabled - using framebuffer-only mode\n");
		// Adjust acceleration mode to reflect reality
		if (acceleration == FIFO_ACCELERATION) {
			acceleration = NO_ACCELERATION;
		} else {
			acceleration = CURSOR_ACCELERATION;
		}
	}
	
	// Enable cursor acceleration if requested and supported
	if (acceleration == CURSOR_ACCELERATION || acceleration == BOTH_ACCELERATION) {
		if (vmwareCapability & SVGA_CAP_CURSOR) {
			VMLog("VMWareFB: Cursor acceleration enabled\n");
		} else {
			IOLog("VMWareFB: WARNING - Cursor acceleration requested but not supported\n");
		}
	}
	
	return YES;
}

// =============================================================================
// LINEAR MODE MANAGEMENT
// =============================================================================

/*
 * Configure display to enter advanced framebuffer mode with acceleration.
 * 
 * This method:
 * 1. Enables SVGA mode (SVGA_REG_ENABLE = 1)
 * 2. Initializes FIFO acceleration if enabled
 * 3. Clears framebuffer to provide clean display
 * 4. Enables cursor acceleration if requested
 */
- (void)enterLinearMode
{
	IOLog("VMWareFB: enterLinearMode.\n");

	[self writeRegister: SVGA_REG_ENABLE value: 1];
	
	// Note: FIFO and acceleration initialization is now handled during driver init
	// This method just enables SVGA mode for the display system
}


/*
 * Set display back to VGA mode.
 *
 * 1. Turn off FIFO. (SVGA_REG_CONFIG_DONE <- 0).
 *
 * 2. Display SVGA (SVGA_REG_ENABLE <- 0)
 */
- (void)revertToVGAMode
{
	IOLog("VMWareFB: revertToVGAMode.\n");
	
	// Disable FIFO processing if it was enabled
	if(acceleration == FIFO_ACCELERATION || acceleration == BOTH_ACCELERATION) 
	{
		if(fifo != NULL) 
		{
			VMLog("VMWareFB: disabling FIFO acceleration\n");
			[self writeRegister: SVGA_REG_CONFIG_DONE value: 0];
		}
	}
	
	// Disable SVGA mode
	[self writeRegister: SVGA_REG_ENABLE value: 0];
	[super revertToVGAMode];
}

/*
 * Unmap the fifo
 */
- free
{
	if(fifo != NULL) 
	{
		VMLog("VMWareFB: unmapping FIFO memory\n");
		[self unmapMemoryRange:FIFO_MEMRANGE 
			 from:(vm_address_t)fifo];
	}
	
	return [super free];
}


/* disabled to be removed when updating fully implemented 

- (port_t) devicePort 
{
	VMLog("VMWareFB: devicePort\n");
	return [super devicePort];
}

- hideCursor: (int) token 
{
	VMLog("VMWareFB: hideCursor\n");
	return [super hideCursor: token];
}

- moveCursor: (Point *)cursorLoc
			 frame: (int) frame
			 token: (int) token 
{
	[self updateFullScreen];
	return [super moveCursor: cursorLoc
								frame: frame
								token: token];
}


- setBrightness: (int) level
					token: (int) token
{
	VMLog("VMWareFB: setBrightness\n");
	return [super setBrightness: level
								token: token];
}


- showCursor: (Point *)cursorLocation
			 frame: (int) frame
			 token: (int) token
{
	VMLog("VMWareFB: showCursor\n");
	return [super showCursor: cursorLocation
								frame: frame
								token: token];	
}
*/

/*
 * Return the VMWare SVGA ID using the given index and value ports.
 */
+ (uint32) getVMwareSVGAIDAtIndexRegister: (uint16)indexRegister
                            valueRegister: (uint16)valueRegister
{
	return VMXGetVMwareSvgaId(indexRegister, valueRegister);
}

@end

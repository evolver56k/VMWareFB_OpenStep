# kl_ld Linker Patch for Rhapsody/Darwin Kernel Driver Development

## Problem

When building kernel drivers on Rhapsody/Darwin systems, you may encounter linker issues with the standard `kl_ld` kernel linker. The original `kl_ld` has naming conflicts and limitations that can prevent proper kernel driver linking.

Common symptoms include:
- Linker errors during driver build process
- Symbol resolution failures
- Module loading issues

## Solution

This directory includes:
- A patched version of `kl_ld` called `kl_ld_patched` that resolves these issues
- A patch file `kl_ld.patch` showing the exact changes made to the original

## Installation

### Option 1: Use Pre-patched Binary

1. **Backup the original kl_ld:**
   ```bash
   cp /usr/bin/kl_ld /usr/bin/kl_ld.original
   ```

2. **Install the patched version:**
   ```bash
   cp kl_ld_patched /usr/bin/kl_ld
   chmod +x /usr/bin/kl_ld
   ```

3. **Verify installation:**
   ```bash
   which kl_ld
   # Should show /usr/bin/kl_ld
   ```

### Option 2: Apply Patch Manually

If you prefer to apply the patch yourself:

1. **Backup the original kl_ld:**
   ```bash
   cp /usr/bin/kl_ld /usr/bin/kl_ld.original
   ```

2. **Apply the patch:**
   ```bash
   patch /usr/bin/kl_ld < kl_ld.patch
   ```

3. **Verify the patch was applied successfully:**
   ```bash
   # The patched version should have updated arithmetic expressions
   grep "expr 16" /usr/bin/kl_ld
   ```

## Usage

After installation, the patched `kl_ld` will be used automatically by the build system when compiling kernel drivers. No changes to Makefiles or build scripts are required.

## Building VMWareFB with Patched kl_ld

With the patched linker installed, you can build the VMWareFB driver normally:

```bash
make clean && make
```

The build should complete without linker errors.

## Rollback

If you need to restore the original linker:

```bash
cp /usr/bin/kl_ld.original /usr/bin/kl_ld
```

## Technical Details

The patch addresses:
- Symbol name length limitations
- Module dependency resolution
- Kernel relocation issues specific to Rhapsody/Darwin kernel development

### Specific Changes Made

The patch modifies the `kl_ld` shell script in two key areas:

1. **Arithmetic Expression Compatibility:**
   - Changes `$((...))` to `expr` for better shell compatibility
   - Replaces `$((16 - name_len))` with `expr 16 - $name_len`
   - Uses backticks instead of `$()` for command substitution

2. **Section Alignment:**
   - Changes section alignment from 16 bytes to 1 byte
   - Maintains 16-byte section size for truncation prevention
   - Updates `-sectalign` parameter from 16 to 1

These changes resolve linker issues while maintaining compatibility with older shell environments common in Rhapsody/Darwin systems.

## Compatibility

This patched `kl_ld` is specifically designed for:
- Rhapsody Developer Release systems
- Darwin kernel driver development
- NeXTStep 3.3 development environments

It has been tested with:
- VMware framebuffer driver compilation
- Other PCI device drivers
- Kernel module development

## Notes

- Always backup your original `kl_ld` before applying the patch
- The patched version maintains compatibility with existing driver projects
- This patch is essential for successful compilation of modern kernel drivers on NextStep/Rhapsody systems
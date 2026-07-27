AvrGccInfo = provider(
    doc = "Information about how to invoke the avr compiler",
    fields = {
        "gcc":    "Path to avr-gcc",
        "objcopy":     "Path to avr-objcopy",
        "mcu":         "MCU model string",
        "compile_flags": "List of extra compile flags",
    },
)

def _avr_toolchain_impl(ctx):
    toolchain_info = platform_common.ToolchainInfo(
        info = AvrGccInfo(
            gcc = ctx.attr.gcc,
            objcopy = ctx.attr.objcopy,
            mcu = ctx.attr.mcu,
            compile_flags = [
                "-Os",                     # Optimize for size
                "-mmcu=" + ctx.attr.mcu,   # Target MCU
            ] + ctx.attr.compile_flags,
        ),
    )
    return [toolchain_info]

avr_toolchain = rule(
    implementation = _avr_toolchain_impl,
    attrs = {
        "gcc":           attr.string(mandatory = True),
        "objcopy":       attr.string(mandatory = True),
        "mcu":           attr.string(mandatory = True),
        "compile_flags": attr.string_list(),
    },
)

def _avr_binary_impl(ctx):
    avr = ctx.toolchains["//:toolchain_type"].info

    elf = ctx.actions.declare_file(ctx.label.name + ".elf")
    hex = ctx.actions.declare_file(ctx.label.name + ".hex")
    
    ctx.actions.run(
        inputs = ctx.files.srcs,
        outputs = [elf],
        executable = avr.gcc,
        arguments = avr.compile_flags + [
            "-o", elf.path,
        ] + [f.path for f in ctx.files.srcs],
        mnemonic = "AvrElf",
    )
    
    ctx.actions.run(
        inputs = [elf],
        outputs = [hex],
        executable = avr.objcopy,
        arguments = ["-O", "ihex", "-R", ".eeprom", elf.path, hex.path],
        mnemonic = "AvrHex",
    )

    return [DefaultInfo(files = depset([elf, hex]))]

avr_binary = rule(
    implementation = _avr_binary_impl,
    attrs = {
        "srcs": attr.label_list(allow_files = [".c"], mandatory = True),
    },

    toolchains = ["//:toolchain_type"]
)

FlashingBitInfo = provider(fields = ["value"])

def _flashing_config_bit_impl(ctx):
    return [FlashingBitInfo(value = ctx.build_setting_value)]

flashing_config_bit = rule(
    implementation = _flashing_config_bit_impl,
    build_setting = config.string(flag = True),
)

AvrFlashingConfigInfo = provider(
    fields = ["avr_programmer_id", "avr_serial"])


def _flashing_config_impl(ctx):
    avr_programmer_id_val = ctx.attr.avr_programmer_id[FlashingBitInfo].value
    avr_serial_val = ctx.attr.avr_serial[FlashingBitInfo].value
    return [AvrFlashingConfigInfo(avr_programmer_id = avr_programmer_id_val, avr_serial = avr_serial_val)]

flashing_config = rule(
    implementation = _flashing_config_impl,
    attrs = {
        "avr_programmer_id": attr.label(mandatory = True),
        "avr_serial":        attr.label(mandatory = True),
    }
)

def _flash_avr_hex_impl(ctx):
    executable_file = ctx.actions.declare_file(ctx.label.name + ".sh")
    
    hex = ctx.files.srcs[1]
    ctx.actions.write(
        output = executable_file,
        content = "#!/bin/bash\navrdude -c {programmer} -p t84 -P {serial} -b 19200 -v -U flash:w:{hex}:i\n".format(hex = hex.short_path, programmer = ctx.attr.programmer[AvrFlashingConfigInfo].avr_programmer_id, serial = ctx.attr.programmer[AvrFlashingConfigInfo].avr_serial),
        is_executable = True,
    )

    return [
        DefaultInfo(
            executable = executable_file,
            runfiles = ctx.runfiles(files = [hex]),
        )
    ]

flash_avr_hex = rule(
    implementation = _flash_avr_hex_impl,
    executable = True,

    attrs = {
        "srcs": attr.label(mandatory = True, allow_files = True),
        "programmer": attr.label(mandatory = True),
    },
)

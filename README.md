# irk

Get the Bluetooth key (IRK) of your iPhone, iPad or Apple Watch for Home Assistant. Run this on your Mac:

```sh
curl -fsSL https://raw.githubusercontent.com/Pallepadehat/irk/main/run.sh | sh
```

Pick your device, approve the macOS prompt, and copy the key.

![Picking a device from the list in irk](docs/pick.png)

![irk showing an example key, ready to paste into Home Assistant](docs/key.png)

It runs once from a temporary folder and deletes itself afterwards, so there's nothing to install or clean up. You need macOS 13 or later.

## Why you need it

iPhones and Apple Watches keep changing their Bluetooth address, so Home Assistant can't recognise them by address alone. With the Identity Resolving Key (IRK) it can. macOS already has the key, but it's buried in XML in Keychain Access.

In Home Assistant, add the [Private BLE Device](https://www.home-assistant.io/integrations/private_ble_device/) integration and paste the key. It also works with [ESPresense](https://espresense.com/apple/), as `irk:<key>`.

## My device isn't listed

Choose **iCloud devices…** at the bottom of the list. This finds devices that were never paired with this Mac, as long as they use the same iCloud account.

Apple only lets its own apps read iCloud records, so `irk` operates Keychain Access for you. The first time, macOS asks you to allow your terminal under **System Settings > Privacy & Security > Accessibility**. That lets anything you run in the terminal control your Mac, so turn it off again afterwards if you don't need it.

iCloud doesn't say which device is which. Match the address with the one on your device, under **Settings > General > About > Bluetooth**.

Still missing? Pair the device with this Mac in **System Settings > Bluetooth**.

## Hex and base64

`irk` gives you the hex key. If you convert the base64 key from Keychain Access to hex yourself, it won't match unless you also reverse the bytes: macOS stores the key back to front. `irk` does that for you.

## Privacy

- `irk` itself makes no network requests and writes nothing to disk. Only [`run.sh`](run.sh) goes online, to download `irk` from this repo's [releases](https://github.com/Pallepadehat/irk/releases). GitHub Actions builds those from the public source.
- macOS asks for your approval before `irk` can read a key.
- For iCloud devices, the record passes through the clipboard for a moment. `irk` then removes it and restores any text you had copied. Clipboard managers may still keep a copy.
- Treat an IRK like a password. Anyone who has it can recognise your device nearby. Don't post it in an issue.

## Keep it installed

You need Swift 5.9 or later.

```sh
git clone https://github.com/Pallepadehat/irk.git
cd irk
make install PREFIX=~/.local
```

| Command | What it does |
| --- | --- |
| `irk` | Pick a device and get its key |
| `irk list` | List devices |
| `irk get <device>` | Print a device's key, by name or address |
| `irk decode [file]` | Print the key from a keychain record, from a file or stdin |

Add `--base64` to print the key as base64. `NO_COLOR` turns colours off.

## Contributing

Bug reports and pull requests are welcome. Run the tests with `make test`.

## License

[MIT](LICENSE)

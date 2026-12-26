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

`irk` lists devices whose Bluetooth pairing is stored in your Mac's system keychain. If yours is missing, pair it with this Mac in **System Settings > Bluetooth**.

Some devices only have a record in iCloud, which Apple doesn't let other apps read. For those, follow [Home Assistant's steps](https://www.home-assistant.io/integrations/private_ble_device/#on-macos), copy the XML, and run `pbpaste | irk decode` with [irk installed](#keep-it-installed).

## Hex and base64

`irk` gives you the hex key. If you convert the base64 key from Keychain Access to hex yourself, it won't match unless you also reverse the bytes: macOS stores the key back to front. `irk` does that for you.

## Privacy

- `irk` itself makes no network requests and writes nothing to disk. Only [`run.sh`](run.sh) goes online, to download `irk` from this repo's [releases](https://github.com/Pallepadehat/irk/releases). GitHub Actions builds those from the public source.
- macOS asks for your approval before `irk` can read a key.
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

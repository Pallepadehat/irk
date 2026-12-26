# irk

Get the Bluetooth Identity Resolving Key (IRK) of your iPhone, Apple Watch or other paired device on a Mac.

iPhones and Apple Watches keep changing their Bluetooth address, so presence tools like [Home Assistant](https://www.home-assistant.io/integrations/private_ble_device/) and [ESPresense](https://espresense.com/apple/) need the device's IRK to recognise it. macOS stores that key, but buries it in a blob of XML in Keychain Access. `irk` digs it out and prints it in the formats those tools accept.

```console
$ irk
Opening Keychain Access.
...
Found it. The clipboard has been cleared.

hex     0f0e0d0c0b0a09080706050403020100
base64  AAECAwQFBgcICQoLDA0ODw==
```

## Install

You need macOS 13 or later and Swift 5.9 or later (Xcode or the Command Line Tools).

```sh
git clone https://github.com/Pallepadehat/irk.git
cd irk
make build
sudo make install
```

This installs to `/usr/local/bin`. To install without `sudo`, pick a folder you own: `make install PREFIX=~/.local`.

## Use

### iPhone and Apple Watch

Your Mac must be signed in to the same iCloud account as the device. Run:

```sh
irk
```

1. Keychain Access opens. Select **Local Items** in the sidebar (**iCloud** before macOS 26).
2. Search for `Bluetooth`.
3. Open the record whose account shows `Public` and your device's address. You'll find the address on the device under **Settings > General > About**.
4. Tick **Show password**, then select all of the XML and copy it.

`irk` spots the copied record, prints the key and clears the clipboard.

**Why isn't this fully automatic?** Apple only lets its own signed apps read these iCloud records. No third-party tool can fetch them directly without weakening macOS security, so `irk` handles everything around that step.

### Devices paired directly with this Mac

```sh
irk list            # show paired devices
irk get "My Watch"  # by name, part of a name, or address
```

macOS may ask for your permission before `irk get` can read the key.

### Saved records and scripts

```sh
irk decode record.xml
pbpaste | irk decode --hex
```

| Option | Prints |
| --- | --- |
| `--hex` | only the hex key |
| `--base64` | only the base64 key |

Messages go to stderr, so stdout holds only the result.

## Which format do I need?

| Tool | Use |
| --- | --- |
| Home Assistant, Private BLE Device | either one |
| ESPresense | hex, as `irk:<hex>` |

The hex key is **not** a plain conversion of the base64 key: its bytes are in reverse order. macOS stores the key back to front, and Home Assistant flips base64 keys itself but takes hex as is. If you converted a key by hand and it never matched, this is probably why.

## Privacy

- `irk` makes no network requests and writes nothing to disk.
- In guided mode it checks the clipboard only while waiting, and clears it once it finds a record. Clipboard managers and Universal Clipboard may still keep a copy.
- Treat an IRK like a password. Anyone who has it can recognise your device nearby. Don't post it in an issue.

## Contributing

Bug reports and pull requests are welcome. Run the tests with `make test`.

## License

[MIT](LICENSE)

# Most — Live Translator

Most translates spoken Polish into English and spoken English into Polish on Windows. It listens to the audio output you select and displays the original text above the translation. Both models run on your computer.

## Set up Most

You need 64-bit Windows, an NVIDIA GPU with a CUDA 12 compatible driver, Python with pip available as `python`, and an internet connection for setup. The two models alone take about 4.45 GB of disk space. Allow additional space for the Python environment, NVIDIA libraries and llama.cpp.

1. Clone the repository or download and extract the ZIP file.
2. Run `Repair.cmd` from the project folder. It creates a Python 3.12 environment, installs dependencies and downloads the models and llama.cpp. It checks the downloaded files against the SHA-256 hashes in `setup.py`.
3. Run `Most.cmd` to open the app. Use the same launcher for subsequent sessions.

## Translate a conversation

1. Wait for **Ready to translate**.
2. Choose the output your call uses. If your headset connects through a Focusrite interface, for example, select **Speakers (Focusrite USB Audio)**.
3. Leave **Auto-detect** selected to switch languages after each pause. If short phrases are misidentified, select **Polish → English** or **English → Polish**.
4. Click **Start listening** and start the call or play a recording. The translation appears after a short pause. Click **Stop** to end capture.

The label beside the device menu shows which source Most uses. **System audio** captures every app playing through the selected output. You may hear your own voice there if microphone monitoring is enabled. **Microphone** captures the selected input directly. Most uses one source at a time.

To switch devices, stop listening, open **Settings**, click **Refresh devices** and select the new source. If the device is missing, check which output your calling app uses.

## Controls

| Shortcut | Action |
| --- | --- |
| F8 | Switch between the full window and floating captions |
| Ctrl + Space | Start or stop listening |
| Ctrl + T | Open **Translate text** in the full window |

Shortcuts work while Most has focus. Use the pin button to keep the full window on top. In **Settings**, adjust the translation text size, pause between phrases and maximum segment length. A shorter pause displays results sooner. A longer pause keeps more of a slow sentence together.

Choose **Type text** to translate up to 700 characters. The latest translation appears at the top, with earlier entries under **Previous translations**. You can copy individual translations to the Windows clipboard. To keep the conversation, stop listening, wait for the last translation and use the download button beside **Previous translations**. The text file includes the latest entry and both languages in chronological order.

## Privacy and limitations

After setup, recognition and translation work offline. Listening starts only when you turn it on. Most keeps the conversation in memory and clears it when you close the window. It does not record audio to disk or save transcripts automatically. It remembers your selected device, text size and timing preferences. The translation service listens on `127.0.0.1` with a random key for each session.

Most displays text for an interpreter to read. It does not send synthesized speech into a call or separate overlapping speakers. A pause between speakers helps language detection. Long stretches of continuous speech may be split mid-word. Check names, numbers and specialized terms against the original audio.

## Troubleshooting

Close Most before running `Repair.cmd` to check the models and restore dependencies. Downloading missing files requires internet access. If the GPU runs out of memory, close other applications using the GPU and restart Most.

The app uses [Whisper large-v3-turbo](https://huggingface.co/mobiuslabsgmbh/faster-whisper-large-v3-turbo), [faster-whisper](https://github.com/SYSTRAN/faster-whisper), Silero VAD, [TranslateGemma 4B Q5_K_M](https://huggingface.co/mradermacher/translategemma-4b-it-GGUF) and [llama.cpp](https://github.com/ggml-org/llama.cpp/releases/tag/b13604). Check the model licenses before redistributing weights.

## Tests

Run the following commands from the project folder in Windows PowerShell after setup. The speech fixtures require the Microsoft Paulina and Zira desktop voices. The fixture script uses the local model to prepare Polish speech from English prompts. Git ignores the generated audio and screenshots.

- `.\tests\voices.ps1` generates four synthetic speech samples.
- `.venv\Scripts\python.exe -X utf8 tests\offline.py` checks speech segmentation, language detection and translation without playing audio.
- `.venv\Scripts\python.exe -X utf8 view.py` checks the English interface and saves screenshots in `tests`.
- `.venv\Scripts\python.exe -X utf8 tests\live.py` plays two quiet samples through the default Windows output and checks the captured translations. Pause other audio before running this test.

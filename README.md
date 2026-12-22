# Most — tłumacz rozmów PL ⇄ EN

Lokalna aplikacja dla Windows, która przechwytuje dźwięk komputera i tłumaczy rozmowy z polskiego na angielski oraz z angielskiego na polski.

## Pierwsze uruchomienie z repozytorium

Potrzebujesz Windows x64, karty NVIDIA ze sterownikiem obsługującym CUDA 12, polecenia `python` z zainstalowanym pip oraz połączenia z internetem na czas instalacji.

1. Sklonuj repozytorium lub pobierz i rozpakuj ZIP.
2. W folderze projektu uruchom `Napraw.cmd`. Skrypt przygotuje lokalne środowisko Pythona 3.12 i pobierze biblioteki, modele oraz llama.cpp. Same modele zajmują około 4,45 GB.
3. Po zakończeniu instalacji uruchom `Most.cmd`. Przy kolejnych uruchomieniach wystarczy ten plik.

## Korzystanie z aplikacji

Poczekaj na gotowość modeli. Wybierz **Wykryj język** i kliknij **Włącz nasłuch**. Zacznij rozmowę w komunikatorze lub odtwórz nagranie. Program po każdej pauzie pokazuje oryginał i większy tekst tłumaczenia.

- Wybierz wyjście, przez które słyszysz rozmówców. Dla rozmowy w słuchawkach podłączonych przez Focusrite wybierz **Głośniki (Focusrite USB Audio)**. Przy zmianie urządzenia zatrzymaj nasłuch, odśwież urządzenia w ustawieniach i włącz go ponownie.
- Nasłuch obejmuje wszystkie programy grające na wybranym wyjściu, w tym muzykę. Wyłącz pozostałe źródła mowy. Twój głos z mikrofonu zwykle nie trafia na wyjście. Mikrofon możesz wybrać jako osobne źródło zamiast wyjścia.
- Zostaw automatyczne rozpoznawanie dla rozmów naprzemiennych. Przy bardzo krótkich zdaniach, nazwach i akcentach model może pomylić język. W prawym górnym rogu karty można ustawić stały kierunek.
- Przy długich wypowiedziach program tłumaczy fragmentami. Ustawienia pozwalają zmienić pauzę, maksymalną długość fragmentu i wielkość tekstu. Krótsza pauza przyspiesza wyświetlanie wyniku. Dłuższa pomaga przy wolnej mowie. Kolejne osoby powinny zrobić pauzę między wypowiedziami.
- **F8** przełącza na małe okno napisów nad innymi aplikacjami. Przycisk pinezki przypina pełne okno. **Ctrl + Spacja** włącza lub zatrzymuje nasłuch. **Ctrl + T** w pełnym oknie otwiera tłumaczenie wpisanego tekstu. Skróty działają, gdy okno Most jest aktywne.
- Ikona pobierania w historii zapisuje rozmowę do pliku TXT w kolejności czasowej. Po zatrzymaniu nasłuchu poczekaj na wynik ostatniej wypowiedzi przed zapisem. Kopiowanie umieszcza tłumaczenie w schowku Windows.

## Prywatność i ograniczenia

Po instalacji rozpoznawanie oraz tłumaczenie działają lokalnie. Nasłuch jest wyłączony przy uruchomieniu. Aplikacja nie nagrywa dźwięku na dysk i nie zapisuje historii automatycznie. Po zamknięciu okna historia znika. Zachowane są preferencje urządzenia i ustawienia wyświetlania oraz podziału wypowiedzi. Proces tłumaczący działa wyłącznie na lokalnym adresie 127.0.0.1 z jednorazowym kluczem sesji.

To narzędzie do pomocy tłumaczowi. Wynik jest tekstem. Program nie podkłada głosu do komunikatora i nie rozdziela osób mówiących jednocześnie. Weryfikuj liczby, nazwiska i specjalistyczne terminy. Zdania bez przerw mogą zostać podzielone w środku słowa.

## Instalacja i diagnostyka

Ta wersja używa Windows x64, karty NVIDIA z CUDA 12, Pythona 3.12 i lokalnych bibliotek z pliku `requirements.txt`. W folderze programu są `Most.cmd` do uruchomienia i `Napraw.cmd` do przywracania zależności oraz weryfikowania modeli. Zamknij Most przed naprawą. Do pobierania brakujących plików potrzebny jest internet. Przy braku pamięci GPU zamknij inne aplikacje obciążające kartę.

Składniki to [Whisper large-v3-turbo](https://huggingface.co/mobiuslabsgmbh/faster-whisper-large-v3-turbo), [faster-whisper](https://github.com/SYSTRAN/faster-whisper), Silero VAD, [TranslateGemma 4B Q5_K_M](https://huggingface.co/mradermacher/translategemma-4b-it-GGUF) i [llama.cpp](https://github.com/ggml-org/llama.cpp/releases/tag/b13604). Pliki wag są przeznaczone do lokalnej instalacji. Przy dalszym udostępnianiu sprawdź warunki licencji poszczególnych modeli.

## Testy

Najpierw uruchom w Windows PowerShell `./tests/voices.ps1`, aby wygenerować próbki głosami Paulina i Zira. Wymaga to zainstalowania obu głosów w systemie. Pliki WAV są pomijane przez Git.

- `.venv\Scripts\python.exe tests\offline.py` przetwarza głosy syntetyczne bez odtwarzania dźwięku.
- `.venv\Scripts\python.exe tests\live.py` odtwarza dwie próbki przez domyślne wyjście Windows i sprawdza tłumaczenie po przechwyceniu dźwięku. Na czas tego testu wyłącz inne źródła dźwięku.

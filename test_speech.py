import argparse
import json
import os
from pathlib import Path
from urllib.request import Request, urlopen


def build_payload(model_name, voice, generation):
    payload = {
        "model": model_name,
        "input": "こんにちは。音声の生成テストです。",
        "voice": voice,
        "response_format": "wav",
    }
    if generation == "v5":
        payload["irodori"] = {"style_caption": "明るく自然な話し方。"}
        if voice == "none":
            payload["irodori"]["voice_caption"] = "明るく自然な女性の声。"
    elif voice == "none":
        payload["irodori"] = {"caption": "明るく自然な女性の声。"}
    return payload


def main():
    from dotenv import dotenv_values

    parser = argparse.ArgumentParser()
    parser.add_argument("--generation", choices=("v4", "v5"), default="v4")
    args = parser.parse_args()
    cfg = {**dotenv_values(".env"), **os.environ}
    voice = input("Voice ID [none]: ").strip() or "none"
    payload = build_payload(cfg.get("IRODORI_MODEL_NAME", "irodori-tts"), voice, args.generation)
    headers = {"Content-Type": "application/json"}
    if cfg.get("IRODORI_API_KEY"):
        headers["Authorization"] = "Bearer " + cfg["IRODORI_API_KEY"]
    req = Request(
        f"http://127.0.0.1:{cfg.get('IRODORI_PORT', '8088')}/v1/audio/speech",
        data=json.dumps(payload).encode(),
        headers=headers,
    )
    print(f"Generating with {args.generation}... First run may download large model files.")
    with urlopen(req, timeout=3600) as response:
        audio = response.read()
    if len(audio) < 44 or audio[:4] != b"RIFF" or audio[8:12] != b"WAVE":
        raise RuntimeError("The response was not a WAV file")
    out = Path(__file__).resolve().parent / "test-output.wav"
    out.write_bytes(audio)
    print(f"Saved: {out}")


if __name__ == "__main__":
    main()

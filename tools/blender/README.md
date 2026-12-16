# Подготовка 3D-моделей (Blender как модуль Python)

Скрипты, которыми модели из архивов автора подготовлены для игры. Нужен `pip install bpy`.
Исходные .glb ожидаются в `/tmp/m3d/`, результат кладётся в `/tmp/proc/out/` (пути в начале скриптов).

* `pipe.py` — упростить, повернуть, выровнять по размеру, при желании добавить рыбе скелет-цепочку
  и движение «плавание». Запуск: `python3 pipe.py "$(cat models.json)"`.
* `kaiju_rig.py` — скелет и движения (idle, walk, roar, attack) для кайдзю.
* `retarget.py` — перенос движений робота X-12 (idle, walk, run, punch, punch2, kick, jump, hurt, down,
  getup, cheer) на скелет другой модели. Запуск: `python3 retarget.py "$(python3 -c 'import json;print(json.dumps(json.load(open("robots.json"))[0]))')"`.

#!/bin/sh
# Звуки Пульта (modules/pult/PultSounds.qml): синтез ffmpeg з формул, без чужих семплів.
# Запуск з кореня репозиторію: sh scripts/pult-sounds.sh
set -e
out=assets/sounds
mkdir -p "$out"
gen() { ffmpeg -loglevel error -y -f lavfi -i "aevalsrc=$2:s=48000:d=$3" -ac 1 -c:a pcm_s16le "$out/pult-$1.wav"; }
# Тік колеса: коротка скляна крапля
gen tick "0.22*sin(2*PI*2400*t)*exp(-t*150)+0.06*sin(2*PI*3600*t)*exp(-t*220)" 0.05
# Клік/вибір: два чисті тони, що згасають
gen click "0.16*(sin(2*PI*1320*t)+0.55*sin(2*PI*1980*t))*exp(-t*28)" 0.16
# Відкриття: тон, що підіймається, і іскра вгорі
gen open "0.16*sin(2*PI*(260*t+760*t*t))*sin(PI*t/0.5)+0.05*sin(2*PI*2640*t)*exp(-pow((t-0.34)*14\,2))" 0.5
# Закриття: тон, що опускається
gen close "0.14*sin(2*PI*(820*t-700*t*t))*sin(PI*t/0.32)" 0.32
# Заряд утримання: низький гул, що росте і підіймається (1.8 с, як анімація)
gen charge "(0.04+0.16*t/1.8)*(sin(2*PI*(70*t+140*pow(t\,3)/(3*1.8*1.8)))+0.5*sin(2*PI*(140*t+280*pow(t\,3)/(3*1.8*1.8)))+0.15*sin(2*PI*(420*t+840*pow(t\,3)/(3*1.8*1.8))))*min(1\,t*8)" 1.8
ls -la "$out"

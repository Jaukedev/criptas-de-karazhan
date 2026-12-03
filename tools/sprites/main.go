// sprites dibuja el píxel-art de Criptas de Karazhan desde texto (16×16 por sprite, una letra por
// color), lo escala ×2 y lo junta en un atlas de 256×256 que WoW lee (Media/Atlas.tga), más
// Sprites.lua con el índice de cada uno. Con un tercer argumento escribe una vista previa PNG.
//
//	go run . ../../CriptasDeKarazhan [vista.png]
package main

import (
	"fmt"
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
	"strings"
)

const (
	N     = 16 // píxeles de cada sprite en el texto
	SCALE = 2  // en el atlas cada sprite mide 32×32: en el juego se dibuja 1:1, sin borrones
	CELL  = N * SCALE
	COLS  = 16
	SIZE  = CELL * COLS
)

var palette = map[byte]color.RGBA{
	'k': {20, 16, 26, 255}, // contorno
	'1': {46, 40, 56, 255}, '2': {68, 60, 80, 255}, '3': {92, 84, 106, 255}, '4': {122, 114, 138, 255}, '5': {150, 142, 165, 255},
	'f': {58, 52, 64, 255}, 'g': {72, 66, 78, 255}, 'h': {40, 36, 46, 255}, // suelo
	'p': {98, 52, 150, 255}, 'q': {140, 90, 200, 255}, 'Q': {60, 30, 96, 255}, // túnica arcana
	'c': {232, 190, 150, 255}, 'C': {190, 140, 105, 255}, // piel
	'y': {232, 196, 74, 255}, 'Y': {170, 130, 40, 255}, // oro
	'e': {200, 204, 215, 255}, 'E': {140, 146, 160, 255}, 'W': {250, 250, 245, 255}, // acero
	'n': {100, 66, 40, 255}, 'N': {70, 44, 28, 255}, 'o': {140, 92, 50, 255}, 'O': {176, 120, 64, 255}, // cuero y madera
	'i': {90, 90, 104, 255}, 'I': {130, 130, 146, 255}, // hierro
	'G': {92, 184, 72, 255}, 'L': {168, 232, 128, 255}, 'D': {42, 110, 48, 255}, // limo
	'u': {214, 206, 176, 255}, 'U': {160, 150, 120, 255}, // hueso
	'r': {210, 40, 40, 255}, 'R': {255, 130, 120, 255}, 'm': {120, 20, 30, 255}, // rojo
	'v': {60, 36, 70, 255}, 'V': {104, 70, 118, 255}, 'x': {150, 110, 160, 255}, // murciélago
	'z': {12, 10, 16, 255}, // vacío
	'b': {60, 140, 230, 255}, 'B': {140, 200, 255, 255}, // arcano azul
	'w': {34, 58, 104, 255}, 'a': {56, 96, 156, 255}, 'A': {120, 170, 220, 255}, // agua
	'F': {240, 140, 40, 255}, 'Z': {255, 220, 120, 255}, // fuego
	'P': {196, 196, 202, 255}, 'X': {238, 238, 242, 255}, 'M': {118, 118, 128, 255}, // túnica neutra (se tiñe con el color de la clase)
	's': {176, 146, 214, 255}, 'S': {128, 98, 168, 255}, // piel de elfo de la noche
	't': {118, 168, 84, 255}, 'T': {80, 122, 56, 255}, // orco
	'j': {170, 180, 166, 255}, 'J': {118, 128, 116, 255}, // no-muerto
	'd': {150, 108, 74, 255}, 'H': {106, 74, 50, 255}, // tauren
	'l': {96, 150, 180, 255}, 'K': {62, 104, 134, 255}, // trol
}

// ---- el arte ----------------------------------------------------------------------------------

var floor1 = []string{
	"gffffffhgffffffh",
	"fffffffhfffffffh",
	"fffffffhfffffffh",
	"fffffffhfffffffh",
	"fffffffhfffffffh",
	"fffffffhfffffffh",
	"fffffffhfffffffh",
	"hhhhhhhhhhhhhhhh",
	"fffhgffffffhgfff",
	"fffhfffffffhffff",
	"fffhfffffffhffff",
	"fffhfffffffhffff",
	"fffhfffffffhffff",
	"fffhfffffffhffff",
	"fffhfffffffhffff",
	"hhhhhhhhhhhhhhhh",
}

var floor2 = []string{
	"gffffffhgffffffh",
	"fffffffhfffffffh",
	"ffhffffhfffffffh",
	"fffhfffhffffgffh",
	"ffffhffhfffffffh",
	"fffffffhfffffffh",
	"fffffffhfffffffh",
	"hhhhhhhhhhhhhhhh",
	"fffhgffffffhgfff",
	"fffhfffffffhffff",
	"fffhffgffffhffff",
	"fffhfffffffhhfff",
	"fffhfffffffhfhff",
	"fffhfffffffhffhf",
	"fffhfffffffhffff",
	"hhhhhhhhhhhhhhhh",
}

var wall = []string{
	"4444444144444441",
	"3333333133333331",
	"2222222122222221",
	"1111111111111111",
	"4441444444414444",
	"3331333333313333",
	"2221222222212222",
	"1111111111111111",
	"4444444144444441",
	"3333333133333331",
	"2222222122222221",
	"1111111111111111",
	"4441444444414444",
	"3331333333313333",
	"2221222222212222",
	"1111111111111111",
}

var pillar = []string{
	"....kkkkkkkk....",
	"...k55555554k...",
	"...k44444443k...",
	"....k333332k....",
	"....k343322k....",
	"....k343322k....",
	"....k343322k....",
	"....k343322k....",
	"....k343322k....",
	"....k343322k....",
	"....k343322k....",
	"....k343322k....",
	"...k44444443k...",
	"...k33333332k...",
	"..k2222222222k..",
	"..kkkkkkkkkkkk..",
}

var doorH = []string{
	"4444444444444444",
	"3kkkkkkkkkkkkkk3",
	"3kooOoooOoooOok3",
	"3kooOoooOoooOok3",
	"3kiiiiiiiiiiiik3",
	"3kooOoooOoooOok3",
	"3kooOoooOoooOok3",
	"3kooOooyyooOook3",
	"3kooOooYYooOook3",
	"3kooOoooOoooOok3",
	"3kooOoooOoooOok3",
	"3kiiiiiiiiiiiik3",
	"3kooOoooOoooOok3",
	"3kooOoooOoooOok3",
	"3kkkkkkkkkkkkkk3",
	"2222222222222222",
}

var openH = []string{
	"4444444444444444",
	"3kkkkkkkkkkkkkk3",
	"3kzzzzzzzzzzzzk3",
	"3kzzzzzzzzzzzzk3",
	"3kzzzzzzzzzzzzk3",
	"3kzzzzzzzzzzzzk3",
	"3kzzzzzzzzzzzzk3",
	"3kzzzzzzzzzzzzk3",
	"3kzzzzzzzzzzzzk3",
	"3kzzzzzzzzzzzzk3",
	"3khhhhhhhhhhhhk3",
	"3khhhhhhhhhhhhk3",
	"3kffffffffffffk3",
	"3kffffffffffffk3",
	"3kgfffffffffffk3",
	"2kffffffffffffk2",
}

var stairs = []string{
	"kkkkkkkkkkkkkkkk",
	"k44444444444444k",
	"k43333333333332k",
	"k43kkkkkkkkkk32k",
	"k43k22222222k32k",
	"k43k21111112k32k",
	"k43k21kkkk12k32k",
	"k43k21kzzk12k32k",
	"k43k21kzzk12k32k",
	"k43k21kkkk12k32k",
	"k43k21111112k32k",
	"k43k22222222k32k",
	"k43kkkkkkkkkk32k",
	"k43333333333332k",
	"k44444444444444k",
	"kkkkkkkkkkkkkkkk",
}

var heroDownBody = []string{
	"................",
	".....kkkkkk.....",
	"....kQppppQk....",
	"...kQpqqqqpQk...",
	"...kpqccccqpk...",
	"...kpckcckcpk...",
	"...kpccccccpk...",
	"....kpCccCpk....",
	"...kQppyyppQk...",
	"..kQpppyypppQk..",
	"..kcQppppppQck..",
	"..kkQppppppQkk..",
	"...kQQppppQQk...",
}

var heroUpBody = []string{
	"................",
	".....kkkkkk.....",
	"....kQppppQk....",
	"...kQpqqqqpQk...",
	"...kpqqqqqqpk...",
	"...kpqqqqqqpk...",
	"...kppqqqqppk...",
	"....kQppppQk....",
	"...kQppppppQk...",
	"..kQppppppppQk..",
	"..kcQppppppQck..",
	"..kkQppppppQkk..",
	"...kQQppppQQk...",
}

var legsA = []string{
	"....kNNkkNNk....",
	"....kNNk.kNNk...",
	"....kkk...kkk...",
}

var legsB = []string{
	"....kNNkkNNk....",
	"...kNNk..kNNk...",
	"...kkk....kkk...",
}

var heroSideBody = []string{
	"................",
	".....kkkkk......",
	"....kQpppQk.....",
	"...kQpqqqpQk....",
	"...kpqqqcccck...",
	"...kpqqckcck....",
	"...kpqqccccck...",
	"....kppkCCck....",
	"....kQppyypk....",
	"...kQpppypppkck.",
	"...kQpppppppk...",
	"...kQpppppppk...",
	"....kQQppQQk....",
}

var sideLegsA = []string{
	".....kNNNk......",
	".....kNkNk......",
	".....kk.kk......",
}

var sideLegsB = []string{
	"....kNNkNNk.....",
	"...kNk...kNk....",
	"...kk.....kk....",
}

var slime1 = []string{
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"......kkkk......",
	"....kkLLLGkk....",
	"...kLLWLGGGGk...",
	"..kLLGGGGGGGGk..",
	"..kLGkGGGGkGGk..",
	".kGGGkGGGGkGGGk.",
	".kGGGGGGGGGGGGk.",
	".kDGGGGGGGGGGDk.",
	"..kDDDDDDDDDDk..",
	"...kkkkkkkkkk...",
}

var slime2 = []string{
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	".....kkkkkk.....",
	"...kkLLWLGGkk...",
	"..kLLGGGGGGGGk..",
	".kLGGkGGGGkGGGk.",
	"kGGGGkGGGGkGGGGk",
	"kGGGGGGGGGGGGGGk",
	"kDGGGGGGGGGGGGDk",
	".kkkkkkkkkkkkkk.",
}

var skelBody = []string{
	"................",
	".....kkkkkk.....",
	"....kuuuuuuk....",
	"...kuuuuuuuuk...",
	"...kurkuukruk...",
	"...kuuuUUuuuk...",
	"....kukukukk....",
	".....kkkkkk.....",
	"....kkukkukk....",
	"...kuk.uu.kuk...",
	"..kuk.kuuk.kuk..",
	"..kk..kuuk..kk..",
	"......kuuk......",
}

var skelLegsA = []string{
	".....kukkuk.....",
	".....kuk.kuk....",
	".....kkk.kkk....",
}

var skelLegsB = []string{
	".....kukkuk.....",
	"....kuk...kuk...",
	"....kkk...kkk...",
}

var bat1 = []string{
	"................",
	"................",
	".kk..........kk.",
	".kVk........kVk.",
	".kVVk......kVVk.",
	".kVxVk.kk.kVxVk.",
	".kVxVVkvvkVVxVk.",
	".kVVVvrvvrvVVVk.",
	"..kVvvvvvvvvVk..",
	"...kkvvvvvvkk...",
	".....kvkkvk.....",
	"......k..k......",
	"................",
	"................",
	"................",
	"................",
}

var bat2 = []string{
	"................",
	"................",
	"................",
	"................",
	"................",
	"......kkkk......",
	".....kvvvvk.....",
	"...kkvrvvrvkk...",
	".kkVVvvvvvvVVkk.",
	"kVVxVVvvvvVVxVVk",
	"kVxVVkvvvvkVVxVk",
	"kVVVk.kvvk.kVVVk",
	".kVk..kvvk..kVk.",
	"..k...k..k...k..",
	"................",
	"................",
}

var sword = []string{
	"................",
	"................",
	"................",
	"................",
	"................",
	"................",
	"...k.kkkkkkkkk..",
	"..kYkeeeeeeeeWk.",
	".knykEEEEEEEEek.",
	"..kYkkkkkkkkkk..",
	"...k............",
	"................",
	"................",
	"................",
	"................",
	"................",
}

var heart = []string{
	"................",
	"..kkk......kkk..",
	".kRRrk....krrrk.",
	"kRWRrrk..krrrrrk",
	"kRRrrrrkkrrrrrrk",
	"krrrrrrrrrrrrrrk",
	"krrrrrrrrrrrrrmk",
	".krrrrrrrrrrrmk.",
	"..krrrrrrrrrmk..",
	"...krrrrrrrmk...",
	"....krrrrrmk....",
	".....krrrmk.....",
	"......krmk......",
	".......kk.......",
	"................",
	"................",
}

// ---- fase 3: enemigos, proyectiles y peligros ----------------------------------------------

var houndTop = []string{
	"................",
	"................",
	"................",
	"................",
	"...........kk...",
	"..........kVVk..",
	"k........kVVxVk.",
	"kVk.....kVVVrVVk",
	".kVkkkkkVVVVVVk.",
	"..kVVVVVVVVVVk..",
	"..kVVVVVVVVVVk..",
	"..kVVkkkkkVVk...",
}

var houndLegsA = []string{
	"..kVk....kVk....",
	"..kVk....kVk....",
	"..kk.....kk.....",
	"................",
}

var houndLegsB = []string{
	".kVk......kVk...",
	"kVk........kVk..",
	"kk..........kk..",
	"................",
}

var ghostTop = []string{
	"................",
	".....kkkkkk.....",
	"....kWWWWWWk....",
	"...kWWWWWWWWk...",
	"..kWWkkWWkkWWk..",
	"..kWWkkWWkkWWk..",
	"..kWWWWWWWWWWk..",
	"..kWWWWkkWWWWk..",
	"..kWWWWWWWWWWk..",
	"..kEWWWWWWWWEk..",
	"..kEWWWWWWWWEk..",
	"..kEEWWWWWWEEk..",
}

var ghostTailA = []string{
	"..kEkEEkkEEkEk..",
	"..k.k..kk..k.k..",
	"................",
	"................",
}

var ghostTailB = []string{
	"..kEEkEEkkEkEk..",
	"...k.kk..kk.k...",
	"................",
	"................",
}

var wisp = []string{
	"................",
	"................",
	"................",
	"......kkkk......",
	"....kkbBBbkk....",
	"...kbBWWBBbk....",
	"..kbBWWBBBBbk...",
	"..kbBBBBBBBbk...",
	"..kbBBkBBkBbk...",
	"..kbBBBBBBBbk...",
	"...kbBBkkBbk....",
	"....kkbbbbkk....",
	"......kkkk......",
	"................",
	"................",
	"................",
}

var bow = []string{
	"................",
	"................",
	"................",
	"............kk..",
	"............kok.",
	".............kok",
	".............eko",
	".............eko",
	".............eko",
	".............eko",
	".............kok",
	"............kok.",
	"............kk..",
	"................",
	"................",
	"................",
}

var orb = []string{
	"................",
	"................",
	"................",
	"................",
	"................",
	"......kkkk......",
	".....kBWWBk.....",
	"....kBWWWBBk....",
	"....kBWWBBbk....",
	"....kBBBBbbk....",
	".....kbbbbk.....",
	"......kkkk......",
	"................",
	"................",
	"................",
	"................",
}

var spikesDown = []string{
	"................",
	"................",
	"..kk...kk...kk..",
	"..kk...kk...kk..",
	"................",
	"................",
	"................",
	"..kk...kk...kk..",
	"..kk...kk...kk..",
	"................",
	"................",
	"................",
	"..kk...kk...kk..",
	"..kk...kk...kk..",
	"................",
	"................",
}

var spikesUp = []string{
	"..We...We...We..",
	"..eE...eE...eE..",
	".keEk.keEk.keEk.",
	".kkkk.kkkk.kkkk.",
	"................",
	"..We...We...We..",
	"..eE...eE...eE..",
	".keEk.keEk.keEk.",
	".kkkk.kkkk.kkkk.",
	"................",
	"..We...We...We..",
	"..eE...eE...eE..",
	".keEk.keEk.keEk.",
	".kkkk.kkkk.kkkk.",
	"................",
	"................",
}

var water = []string{
	"wwwwwwwwwwwwwwww",
	"waAaawwwwwwaAaaw",
	"wwwwwwaAaawwwwww",
	"wwwwwwwwwwwwwwww",
	"wwwwwwwwwwwwwwww",
	"wwwaAaawwwwwwwww",
	"wwwwwwwwwaAaawww",
	"wwwwwwwwwwwwwwww",
	"wwwwwwwwwwwwwwww",
	"waAaawwwwwwaAaaw",
	"wwwwwwaAaawwwwww",
	"wwwwwwwwwwwwwwww",
	"wwwwwwwwwwwwwwww",
	"wwwaAaawwwwwwwww",
	"wwwwwwwwwaAaawww",
	"wwwwwwwwwwwwwwww",
}

var fireRune = []string{
	"................",
	"................",
	".....kkkkkk.....",
	"...kkFFFFFFkk...",
	"..kFF......FFk..",
	"..kF..kZZk..Fk..",
	".kF..kZFFZk..Fk.",
	".kF..ZFFFFZ..Fk.",
	".kF..ZFFFFZ..Fk.",
	".kF..kZFFZk..Fk.",
	"..kF..kZZk..Fk..",
	"..kFF......FFk..",
	"...kkFFFFFFkk...",
	".....kkkkkk.....",
	"................",
	"................",
}

// ---- fases 4 y 5: botín ----------------------------------------------------------------------

func blank(rows map[int]string) []string {
	out := make([]string, N)
	for i := range out {
		if r, ok := rows[i]; ok {
			out[i] = r
		} else {
			out[i] = "................"
		}
	}
	return out
}

var coin = blank(map[int]string{
	4: "......kkkk......", 5: ".....kyyyYk.....", 6: "....kyWyyyYk....", 7: "....kyyyYyYk....",
	8: "....kyyyYyYk....", 9: "....kyyyyyYk....", 10: ".....kYYYYk.....", 11: "......kkkk......",
})

var keyArt = blank(map[int]string{
	5: "..kkk...........", 6: ".kyyyk..........", 7: "kyWkyykkkkkkkk..",
	8: "kyykyyyyyyyyyYk.", 9: ".kyyyk.kYk.kYk..", 10: "..kkk...k...k...",
})

var bombArt = blank(map[int]string{
	2: "..........kZ....", 3: ".........kF.....", 4: "........kn......", 5: ".....kkkkk......",
	6: "...kk11111kk....", 7: "..k1124111111k..", 8: ".k112411111111k.", 9: ".k111111111111k.",
	10: ".k111111111111k.", 11: ".k111111111111k.", 12: "..k1111111111k..", 13: "...kk111111kk...",
	14: ".....kkkkkk.....",
})

var vial = blank(map[int]string{
	2: "......kkkk......", 3: "......kook......", 4: "......kkkk......", 5: "......kWek......",
	6: "......kWek......", 7: ".....kWbbbk.....", 8: "....kWbBbbbk....", 9: "...kbBBbbbbbk...",
	10: "...kbBbbbbbbk...", 11: "...kbbbbbbbbk...", 12: "....kbbbbbbk....", 13: ".....kkkkkk.....",
})

var chest = blank(map[int]string{
	3: "...kkkkkkkkkk...", 4: "..kOOOOOOOOOOk..", 5: ".kOooooooooooOk.", 6: ".kooooooooooook.",
	7: ".kiiiiiiyyiiiik.", 8: ".kiiiiiyYYiiiik.", 9: ".kOoooooYYoooOk.", 10: ".kooooooooooook.",
	11: ".kooooooooooook.", 12: ".kOooooooooooOk.", 13: ".kkkkkkkkkkkkkk.",
})

var chestOpen = blank(map[int]string{
	3: "...kkkkkkkkkk...", 4: "..kOOOOOOOOOOk..", 5: "..kkkkkkkkkkkk..", 6: ".kzzyzzZzzyzzzk.",
	7: ".kiiiiiiiiiiiik.", 8: ".kooooooooooook.", 9: ".kOooooooooooOk.", 10: ".kooooooooooook.",
	11: ".kooooooooooook.", 12: ".kOooooooooooOk.", 13: ".kkkkkkkkkkkkkk.",
})

var padlock = blank(map[int]string{
	6: "......kkkk......", 7: ".....kyyyyk.....", 8: ".....kyYYyk.....", 9: ".....kykkyk.....",
	10: ".....kyyyyk.....", 11: "......kkkk......",
})

var altar = blank(map[int]string{
	4: "......kkkk......", 5: ".....kZFFZk.....", 6: "......kFFk......", 7: "...kkkkkkkkkk...",
	8: "..k5555555555k..", 9: "..k4444444444k..", 10: "...k33333333k...", 11: "...k32233223k...",
	12: "...k33333333k...", 13: "..k2222222222k..", 14: "..kkkkkkkkkkkk..",
})

var crack = blank(map[int]string{
	3: ".......k........", 4: "......kk........", 5: "......k.k.......", 6: ".....k...k......",
	7: ".....kk...k.....", 8: "....k.k...k.....", 9: "...k...k........", 10: "........k.......",
})

// overlay pone encima lo que no sea transparente
func overlay(base, top []string) []string {
	out := make([]string, N)
	for y := range base {
		b := []byte(base[y])
		for x := 0; x < N; x++ {
			if top[y][x] != '.' {
				b[x] = top[y][x]
			}
		}
		out[y] = string(b)
	}
	return out
}

// swap cambia colores de la paleta (p. ej. la túnica del héroe por otra)
func swap(s []string, m map[byte]byte) []string {
	out := make([]string, N)
	for y, row := range s {
		b := []byte(row)
		for x := range b {
			if to, ok := m[b[x]]; ok {
				b[x] = to
			}
		}
		out[y] = string(b)
	}
	return out
}

func join(parts ...[]string) []string {
	var out []string
	for _, p := range parts {
		out = append(out, p...)
	}
	return out
}

func transpose(s []string) []string {
	out := make([]string, N)
	for y := 0; y < N; y++ {
		b := make([]byte, N)
		for x := 0; x < N; x++ {
			b[x] = s[x][y]
		}
		out[y] = string(b)
	}
	return out
}

// recolor cambia los rojos por gris; con half, solo la mitad derecha (medio corazón)
func recolor(s []string, half bool) []string {
	out := make([]string, N)
	for y, row := range s {
		b := []byte(row)
		for x := range b {
			if half && x < N/2 {
				continue
			}
			switch b[x] {
			case 'r', 'R', 'W':
				b[x] = '2'
			case 'm':
				b[x] = '1'
			}
		}
		out[y] = string(b)
	}
	return out
}

// el aprendiz espectral: túnica azul, cara pálida
var mageColors = map[byte]byte{'p': 'b', 'q': 'B', 'Q': 'i', 'c': 'u', 'C': 'U', 'y': 'B', 'N': 'i'}

type sprite struct {
	name string
	art  []string
}

func sprites() []sprite {
	return append(heroFrames(), []sprite{
		{"floor1", floor1}, {"floor2", floor2}, {"wall", wall}, {"pillar", pillar},
		{"doorH", doorH}, {"doorV", transpose(doorH)}, {"openH", openH}, {"openV", transpose(openH)},
		{"stairs", stairs},
		{"slime1", slime1}, {"slime2", slime2},
		{"skel1", join(skelBody, skelLegsA)}, {"skel2", join(skelBody, skelLegsB)},
		{"bat1", bat1}, {"bat2", bat2},
		{"swordR", sword}, {"swordD", transpose(sword)},
		{"heart", heart}, {"heartHalf", recolor(heart, true)}, {"heartEmpty", recolor(heart, false)},
		{"hound1", join(houndTop, houndLegsA)}, {"hound2", join(houndTop, houndLegsB)},
		{"ghost1", join(ghostTop, ghostTailA)}, {"ghost2", join(ghostTop, ghostTailB)},
		{"wisp1", wisp}, {"wisp2", swap(wisp, map[byte]byte{'b': 'F', 'B': 'Z'})},
		{"mage1", swap(join(heroDownBody, legsA), mageColors)}, {"mage2", swap(join(heroDownBody, legsB), mageColors)},
		{"archer1", overlay(join(skelBody, skelLegsA), bow)}, {"archer2", overlay(join(skelBody, skelLegsB), bow)},
		{"orb", orb}, {"spikesDown", spikesDown}, {"spikesUp", spikesUp}, {"water", water}, {"fireRune", fireRune},
		{"coin", coin}, {"key", keyArt}, {"bomb", bombArt}, {"mana", vial},
		{"chest", chest}, {"chestOpen", chestOpen}, {"chestLocked", overlay(chest, padlock)},
		{"chestCursed", swap(chest, map[byte]byte{'o': 'V', 'O': 'x', 'i': 'v', 'y': 'r', 'Y': 'm'})},
		{"altar", altar}, {"wallCracked", overlay(wall, crack)},
	}...)
}

func check(sp sprite) {
	if len(sp.art) != N {
		panic(fmt.Sprintf("%s: %d filas, deben ser %d", sp.name, len(sp.art), N))
	}
	for y, row := range sp.art {
		if len(row) != N {
			panic(fmt.Sprintf("%s fila %d: %d columnas, deben ser %d: %q", sp.name, y, len(row), N, row))
		}
		for x := 0; x < N; x++ {
			if _, ok := palette[row[x]]; !ok && row[x] != '.' {
				panic(fmt.Sprintf("%s fila %d col %d: color %q sin paleta", sp.name, y, x, row[x]))
			}
		}
	}
}

func main() {
	if len(os.Args) < 2 {
		fmt.Println("uso: sprites <carpeta del addon> [vista.png]")
		os.Exit(2)
	}
	addon := os.Args[1]
	img := image.NewRGBA(image.Rect(0, 0, SIZE, SIZE))
	list := sprites()
	if len(list) > COLS*COLS {
		panic("el atlas está lleno")
	}
	var lua strings.Builder
	lua.WriteString("-- Generado por tools/sprites. No editar: cambia el arte allá y vuelve a correrlo.\n")
	lua.WriteString("local _, ns = ...\nns = ns or {}\n")
	fmt.Fprintf(&lua, "ns.ATLAS = { file = \"Interface\\\\AddOns\\\\CriptasDeKarazhan\\\\Media\\\\Atlas\", cols = %d, size = %d, cell = %d }\n", COLS, SIZE, CELL)
	lua.WriteString("ns.SPRITES = {\n")
	for i, sp := range list {
		check(sp)
		cx, cy := (i%COLS)*CELL, (i/COLS)*CELL
		for y := 0; y < N; y++ {
			for x := 0; x < N; x++ {
				c, ok := palette[sp.art[y][x]]
				if !ok {
					continue
				}
				for dy := 0; dy < SCALE; dy++ {
					for dx := 0; dx < SCALE; dx++ {
						img.SetRGBA(cx+x*SCALE+dx, cy+y*SCALE+dy, c)
					}
				}
			}
		}
		fmt.Fprintf(&lua, "\t%s = %d,\n", sp.name, i)
	}
	lua.WriteString("}\n")
	media := filepath.Join(addon, "Media")
	must(os.MkdirAll(media, 0o755))
	must(os.WriteFile(filepath.Join(media, "Atlas.tga"), tga(img), 0o644))
	must(os.WriteFile(filepath.Join(addon, "Sprites.lua"), []byte(lua.String()), 0o644))
	fmt.Printf("%d sprites en Media/Atlas.tga\n", len(list))
	if len(os.Args) > 2 {
		must(preview(img, os.Args[2]))
	}
}

// TGA sin comprimir, 32 bits, origen arriba a la izquierda.
func tga(img *image.RGBA) []byte {
	w, h := img.Bounds().Dx(), img.Bounds().Dy()
	out := make([]byte, 18, 18+w*h*4)
	out[2] = 2
	out[12], out[13] = byte(w), byte(w>>8)
	out[14], out[15] = byte(h), byte(h>>8)
	out[16] = 32
	out[17] = 0x28
	for y := 0; y < h; y++ {
		for x := 0; x < w; x++ {
			c := img.RGBAAt(x, y)
			out = append(out, c.B, c.G, c.R, c.A)
		}
	}
	return out
}

func preview(img *image.RGBA, path string) error {
	const z = 3
	b := img.Bounds()
	out := image.NewRGBA(image.Rect(0, 0, b.Dx()*z, b.Dy()*z))
	for y := 0; y < b.Dy()*z; y++ {
		for x := 0; x < b.Dx()*z; x++ {
			c := img.RGBAAt(x/z, y/z)
			if c.A == 0 {
				c = color.RGBA{36, 30, 44, 255}
				if (x/(CELL*z)+y/(CELL*z))%2 == 0 {
					c = color.RGBA{44, 38, 54, 255}
				}
			}
			out.SetRGBA(x, y, c)
		}
	}
	f, err := os.Create(path)
	if err != nil {
		return err
	}
	defer f.Close()
	return png.Encode(f, out)
}

func must(err error) {
	if err != nil {
		fmt.Println("FALLA:", err)
		os.Exit(1)
	}
}

// ---- fase 6: razas y clases ----------------------------------------------------------------------
// El héroe se dibuja en dos capas: la túnica en gris (el juego la tiñe con el color de la clase) y el
// cuerpo con la piel y los rasgos de la raza.

func robeLayer(s []string) []string {
	return mapPixels(s, func(c byte) byte {
		switch c {
		case 'p':
			return 'P'
		case 'q':
			return 'X'
		case 'Q':
			return 'M'
		}
		return '.'
	})
}

func bodyLayer(s []string) []string {
	return mapPixels(s, func(c byte) byte {
		if c == 'p' || c == 'q' || c == 'Q' {
			return '.'
		}
		return c
	})
}

func mapPixels(s []string, f func(byte) byte) []string {
	out := make([]string, N)
	for y, row := range s {
		b := []byte(row)
		for x := range b {
			b[x] = f(b[x])
		}
		out[y] = string(b)
	}
	return out
}

// outer deja solo lo que asoma por los lados de la cabeza (orejas, cuernos, trenzas): lo que se ve
// de espaldas
func outer(s []string) []string {
	out := make([]string, N)
	for y, row := range s {
		b := []byte(row)
		for x := range b {
			if x >= 5 && x <= 10 {
				b[x] = '.'
			}
		}
		out[y] = string(b)
	}
	return out
}

type race struct {
	id         string
	skin       map[byte]byte
	down, side []string
}

var races = []race{
	{"human", nil, blank(nil), blank(nil)},
	{"dwarf", nil,
		blank(map[int]string{7: ".....nnnnnn.....", 8: "......nnnn......", 9: ".......nn......."}),
		blank(map[int]string{7: ".......nnnn.....", 8: "........nnn....."})},
	{"nightelf", map[byte]byte{'c': 's', 'C': 'S'},
		blank(map[int]string{3: ".s............s.", 4: "..s..........s.."}),
		blank(map[int]string{3: ".s..............", 4: "..s............."})},
	{"gnome", nil,
		blank(map[int]string{4: "..R..........R..", 5: "..RR........RR.."}),
		blank(map[int]string{4: "..R.............", 5: "..RR............"})},
	{"orc", map[byte]byte{'c': 't', 'C': 'T'},
		blank(map[int]string{7: "......W..W......"}),
		blank(map[int]string{7: "..........W....."})},
	{"undead", map[byte]byte{'c': 'j', 'C': 'J'},
		blank(map[int]string{5: "......y..y......"}),
		blank(map[int]string{5: "........y......."})},
	{"tauren", map[byte]byte{'c': 'd', 'C': 'H'},
		blank(map[int]string{0: "..uu........uu..", 1: "...u........u..."}),
		blank(map[int]string{0: "....uu..........", 1: "....u..........."})},
	{"troll", map[byte]byte{'c': 'l', 'C': 'K'},
		blank(map[int]string{3: ".l............l.", 4: "..l..........l..", 7: "......W..W......"}),
		blank(map[int]string{3: ".l..............", 4: "..l.............", 7: "..........W....."})},
}

func heroFrames() []sprite {
	frames := []struct {
		name string
		art  []string
		view byte
	}{
		{"Down1", join(heroDownBody, legsA), 'd'}, {"Down2", join(heroDownBody, legsB), 'd'},
		{"Up1", join(heroUpBody, legsA), 'u'}, {"Up2", join(heroUpBody, legsB), 'u'},
		{"Side1", join(heroSideBody, sideLegsA), 's'}, {"Side2", join(heroSideBody, sideLegsB), 's'},
	}
	var out []sprite
	for _, f := range frames {
		out = append(out, sprite{"robe" + f.name, robeLayer(f.art)})
	}
	for _, r := range races {
		for _, f := range frames {
			feat := r.down
			if f.view == 'u' {
				feat = outer(r.down)
			} else if f.view == 's' {
				feat = r.side
			}
			out = append(out, sprite{r.id + f.name, overlay(swap(bodyLayer(f.art), r.skin), feat)})
		}
	}
	return out
}

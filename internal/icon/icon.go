// Package icon draws the tray icon.
package icon

import (
	"bytes"
	"encoding/binary"
	"image"
	"image/color"
	"image/png"
	"math"
)

const size = 32

// PNG draws a round WiFiMerger badge (signal arcs converging into a merged trunk):
// emerald when system-wide mode is on, slate grey when off.
func PNG(on bool) []byte {
	bg := color.NRGBA{100, 116, 139, 255}
	if on {
		bg = color.NRGBA{16, 185, 129, 255}
	}
	// Dual converging branches + lower trunk + wireless wave arcs above.
	segs := [][4]float64{
		{9, 11, 16, 17},
		{23, 11, 16, 17},
		{16, 17, 16, 26},
	}
	// Upper Wi-Fi arc segments around center (16, 14).
	for _, radius := range []float64{6.5, 10.5} {
		for i := 0; i < 12; i++ {
			a := (-135 + float64(i)*90.0/12.0) * math.Pi / 180
			b := (-135 + float64(i+1)*90.0/12.0) * math.Pi / 180
			segs = append(segs, [4]float64{
				16 + radius*math.Cos(a), 14 + radius*math.Sin(a),
				16 + radius*math.Cos(b), 14 + radius*math.Sin(b),
			})
		}
	}
	img := image.NewNRGBA(image.Rect(0, 0, size, size))
	for y := 0; y < size; y++ {
		for x := 0; x < size; x++ {
			px, py := float64(x)+0.5, float64(y)+0.5
			disc := clamp01(15.5 - math.Hypot(px-16, py-16) + 0.5)
			if disc == 0 {
				continue
			}
			glyph := 0.0
			for _, s := range segs {
				glyph = math.Max(glyph, clamp01(1.4-distToSeg(px, py, s[0], s[1], s[2], s[3])+0.5))
			}
			img.SetNRGBA(x, y, color.NRGBA{
				R: uint8(float64(bg.R)*(1-glyph) + 255*glyph),
				G: uint8(float64(bg.G)*(1-glyph) + 255*glyph),
				B: uint8(float64(bg.B)*(1-glyph) + 255*glyph),
				A: uint8(disc * 255),
			})
		}
	}
	var pngBuf bytes.Buffer
	png.Encode(&pngBuf, img)
	return pngBuf.Bytes()
}

// ICO wraps the PNG in an .ico container, which is what Windows wants.
func ICO(on bool) []byte {
	p := PNG(on)
	var ico bytes.Buffer
	binary.Write(&ico, binary.LittleEndian, [3]uint16{0, 1, 1}) // ICONDIR: reserved, type=icon, count=1
	ico.Write([]byte{size, size, 0, 0})                         // width, height, colors, reserved
	binary.Write(&ico, binary.LittleEndian, [2]uint16{1, 32})   // planes, bit depth
	binary.Write(&ico, binary.LittleEndian, uint32(len(p)))
	binary.Write(&ico, binary.LittleEndian, uint32(22)) // image offset: 6 + 16
	ico.Write(p)
	return ico.Bytes()
}

func clamp01(v float64) float64 { return math.Max(0, math.Min(1, v)) }

func distToSeg(px, py, ax, ay, bx, by float64) float64 {
	dx, dy := bx-ax, by-ay
	t := 0.0 // a segment of no length is a dot
	if l := dx*dx + dy*dy; l > 0 {
		t = clamp01(((px-ax)*dx + (py-ay)*dy) / l)
	}
	return math.Hypot(px-(ax+t*dx), py-(ay+t*dy))
}

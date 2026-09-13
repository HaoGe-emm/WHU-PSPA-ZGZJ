/** @type {import('tailwindcss').Config} */
import typography from '@tailwindcss/typography';

/** @type {import('tailwindcss').Config} */
export default {
  content: ['./src/**/*.{astro,html,js,jsx,md,mdx,ts,tsx}'],
  theme: {
    extend: {
      colors: {
        // 武大珞珈绿 + 樱粉点缀
        brand: {
          50: '#eef7f2',
          100: '#d6ebe0',
          200: '#aed7c2',
          300: '#7fbd9d',
          400: '#549d79',
          500: '#35825f',
          600: '#26684d',
          700: '#1f533f',
          800: '#1b4335',
          900: '#17382d',
        },
        accent: {
          400: '#ff8fab',
          500: '#fb7185',
          600: '#e11d48',
        },
        ink: {
          900: '#0f1419',
          800: '#161c23',
          700: '#1e252e',
          600: '#2a323d',
          500: '#3b4552',
        },
      },
      fontFamily: {
        sans: ['system-ui', '-apple-system', 'PingFang SC', 'Microsoft YaHei', 'sans-serif'],
      },
      boxShadow: {
        card: '0 1px 2px rgba(0,0,0,.06), 0 4px 16px rgba(0,0,0,.05)',
      },
    },
  },
  plugins: [typography],
};
